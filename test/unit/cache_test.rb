# encoding: utf-8
require 'test_helper'

class CacheTest < GeocoderTestCase

  ##
  # Simulate a Redis-like store whose class name is not recognized by the
  # cache store lookup (e.g. a Redis client wrapped in a custom class).
  #
  class RedisLikeStore
    attr_reader :last_set_options

    def initialize
      @data = {}
    end

    def set(key, value, options = {})
      @data[key] = value
      @last_set_options = options
    end

    def get(key)
      @data[key]
    end

    def del(key)
      @data.delete(key)
    end
  end

  def setup
    super
    @tempfile = Tempfile.new("log")
    @logger = Logger.new(@tempfile.path)
    Geocoder.configure(logger: @logger)
  end

  def teardown
    Geocoder.configure(logger: :kernel)
    @logger.close
    @tempfile.close
  end

  def test_second_occurrence_of_request_is_cache_hit
    Geocoder.configure(:use_https => false)
    Geocoder.configure(:cache => {})
    Geocoder::Lookup.all_services_except_test.each do |l|
      next if
        # local, does not use cache
        l == :maxmind_local ||
        l == :geoip2 ||
        l == :ip2location_lite ||
        # uses the AWS gem, not HTTP requests with caching
        l == :amazon_location_service
      Geocoder.configure(:lookup => l)
      set_api_key!(l)
      results = Geocoder.search("Madison Square Garden")
      assert !results.first.cache_hit,
        "Lookup #{l} returned erroneously cached result."
      results = Geocoder.search("Madison Square Garden")
      assert results.first.cache_hit,
        "Lookup #{l} did not return cached result."
    end
  end

  def test_google_over_query_limit_does_not_hit_cache
    Geocoder.configure(:cache => {})
    Geocoder.configure(:lookup => :google)
    set_api_key!(:google)
    Geocoder.configure(:always_raise => :all)
    assert_raises Geocoder::OverQueryLimitError do
      Geocoder.search("over limit")
    end
    lookup = Geocoder::Lookup.get(:google)
    assert_equal false, lookup.instance_variable_get(:@cache_hit)
    assert_raises Geocoder::OverQueryLimitError do
      Geocoder.search("over limit")
    end
    assert_equal false, lookup.instance_variable_get(:@cache_hit)
  end

  def test_bing_service_unavailable_without_raising_does_not_hit_cache
    Geocoder.configure(cache: {}, lookup: :bing, always_raise: [])
    set_api_key!(:bing)
    lookup = Geocoder::Lookup.get(:bing)

    Geocoder.search("service unavailable")
    assert_false lookup.instance_variable_get(:@cache_hit)

    Geocoder.search("service unavailable")
    assert_false lookup.instance_variable_get(:@cache_hit)
  end

  def test_unparseable_response_is_not_cached
    lookup, bodies = lookup_with_responses(:nominatim, "invalid json", fixture(:nominatim))
    assert_equal [], lookup.search("74.200.247.59")
    assert_next_response_is_cached(lookup, bodies)
  end

  def test_unparseable_response_with_raising_is_not_cached
    lookup, bodies = lookup_with_responses(:nominatim, "invalid json", fixture(:nominatim))
    Geocoder.configure(always_raise: :all)
    assert_raises(Geocoder::ResponseParseError) { lookup.search("74.200.247.59") }
    assert_next_response_is_cached(lookup, bodies)
  end

  def test_response_rejected_by_parser_of_lookup_is_not_cached
    {
      geocoder_ca: "invalid jsonp",
      nominatim: "Bandwidth limit exceeded",
      ipapi_com: "invalid json",
      freegeoip: "<html><title>404 Not Found</title></html>"
    }.each do |l, body|
      lookup, bodies = lookup_with_responses(l, body, fixture(l))
      assert_equal [], lookup.search("74.200.247.59")
      assert_next_response_is_cached(lookup, bodies)
    end
  end

  def test_malformed_csv_response_is_not_cached
    lookup, bodies = lookup_with_responses(:maxmind, '<a href="/">', fixture(:maxmind))
    assert_raises(CSV::MalformedCSVError) { lookup.search("74.200.247.59") }
    assert_next_response_is_cached(lookup, bodies)
  end

  def test_response_is_cached_with_original_encoding
    lookup, _ = lookup_with_responses(:maxmind, fixture(:maxmind).b)
    cache = Geocoder.config.cache
    # copy values like an external store does
    cache.define_singleton_method(:[]=) { |key, value| store(key, value.dup) }
    lookup.search("74.200.247.59")
    assert_equal [Encoding::BINARY], cache.values.map(&:encoding)
  end

  def test_response_is_cached_with_key_of_its_request
    lookup, _ = lookup_with_responses(:nominatim, fixture(:nominatim))
    Geocoder.configure(language: :en)
    original = lookup.method(:make_api_request)
    lookup.define_singleton_method(:make_api_request) do |query|
      Geocoder.configure(language: :fr)
      original.call(query)
    end
    lookup.search("74.200.247.59")
    assert_match(/accept-language=en/, Geocoder.config.cache.keys.first)
  end

  def test_empty_result_is_cached
    lookup, bodies = lookup_with_responses(:nominatim, "[]", fixture(:nominatim))
    2.times { assert_equal [], lookup.search("74.200.247.59") }
    assert_equal 1, bodies.size, "Empty result was not cached."
  end

  def test_expire_all_urls
    Geocoder.configure(cache: {}, cache_options: {prefix: "geocoder:"})
    lookup = Geocoder::Lookup.get(:nominatim)
    lookup.cache['http://api.nominatim.com/'] = 'data'
    assert_operator 0, :<, lookup.cache.send(:keys).size
    lookup.cache.expire(:all)
    assert_equal 0, lookup.cache.send(:keys).size
  end

  def test_expire_all_only_removes_keys_with_prefix
    Geocoder.configure(cache: {}, cache_options: {prefix: "geocoder:"})
    lookup = Geocoder::Lookup.get(:nominatim)
    lookup.cache['http://api.nominatim.com/'] = 'data'
    store = lookup.cache.send(:store_service).send(:store)
    store['unrelated-key'] = 'do not delete'
    lookup.cache.expire(:all)
    assert_equal 'do not delete', store['unrelated-key']
    assert_nil lookup.cache['http://api.nominatim.com/']
  end

  def test_cache_store_instance_is_used_directly
    store_service = Geocoder::CacheStore::Generic.new({}, {})
    cache = Geocoder::Cache.new(store_service, {})
    assert_same store_service, cache.send(:store_service)
  end

  def test_cache_store_instance_applies_expiration
    redis_like_store = RedisLikeStore.new
    store_service = Geocoder::CacheStore::Redis.new(redis_like_store, {expiration: 120})
    cache = Geocoder::Cache.new(store_service, {})
    cache["http://example.com/"] = "data"
    assert_equal "data", cache["http://example.com/"]
    assert_equal({ex: 120}, redis_like_store.last_set_options)
  end

  def test_cache_store_instance_without_expiration
    redis_like_store = RedisLikeStore.new
    store_service = Geocoder::CacheStore::Redis.new(redis_like_store, {})
    cache = Geocoder::Cache.new(store_service, {})
    cache["http://example.com/"] = "data"
    assert_equal "data", cache["http://example.com/"]
    assert_equal({}, redis_like_store.last_set_options)
  end

  def test_cache_store_instance_expire_single_url
    store_service = Geocoder::CacheStore::Redis.new(RedisLikeStore.new, {})
    cache = Geocoder::Cache.new(store_service, {})
    cache["http://example.com/"] = "data"
    cache.expire("http://example.com/")
    assert_nil cache["http://example.com/"]
  end

  def test_expire_single_url_adds_prefix
    [
      Geocoder::CacheStore::Generic.new({}, {prefix: "geocoder:"}),
      Geocoder::CacheStore::Redis.new(RedisLikeStore.new, {prefix: "geocoder:"})
    ].each do |store_service|
      cache = Geocoder::Cache.new(store_service, {})
      cache["http://example.com/"] = "data"
      cache.expire("http://example.com/")
      assert_nil cache["http://example.com/"]
    end
  end

  def test_generic_cache_store_instance_expire_single_url
    store_service = Geocoder::CacheStore::Generic.new({}, {})
    cache = Geocoder::Cache.new(store_service, {})
    cache["http://example.com/"] = "data"
    cache.expire("http://example.com/")
    assert_nil cache["http://example.com/"]
  end

  private # ------------------------------------------------------------------

  ##
  # New lookup that uses up the given response bodies, one per request.
  #
  def lookup_with_responses(name, *bodies)
    Geocoder.configure(cache: {}, lookup: name, ip_lookup: name)
    set_api_key!(name)
    lookup = Geocoder::Lookup.get(name).class.new
    lookup.define_singleton_method(:make_api_request) do |_query|
      MockHttpResponse.new(body: bodies.shift, code: 200)
    end
    [lookup, bodies]
  end

  def fixture(name)
    lookup = Geocoder::Lookup.get(name)
    lookup.send(:read_fixture, lookup.send(:default_fixture_filename)).body
  end

  def assert_next_response_is_cached(lookup, bodies)
    [false, true].each do |cache_hit|
      results = lookup.search("74.200.247.59")
      assert_equal cache_hit, results.first&.cache_hit, "Lookup #{lookup.name}"
    end
    assert_equal [], bodies
  end
end
