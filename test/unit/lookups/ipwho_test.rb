# encoding: utf-8
require 'test_helper'

class IpwhoTest < GeocoderTestCase
  def setup
    super
    Geocoder.configure(ip_lookup: :ipwho, api_key: 'abc123')
  end

  def test_ipwho_result_attributes
    result = Geocoder.search('18.3.8.190').first
    assert_equal '18.3.8.190', result.ip
    assert_equal 'Cambridge', result.city
    assert_equal 'Massachusetts', result.state
    assert_equal 'MA', result.state_code
    assert_equal '02139', result.postal_code
    assert_equal 'United States', result.country
    assert_equal 'US', result.country_code
    assert_equal 'North America', result.continent
    assert_equal 'NA', result.continent_code
    assert_equal 'Cambridge, Massachusetts, United States', result.address
    assert_in_delta 42.3649, result.latitude, 0.0001
    assert_in_delta(-71.0987, result.longitude, 0.0001)
    assert_equal 20, result.accuracy_radius
    assert_equal 'America/New_York', result.time_zone
    assert_equal 'USD', result.currency['code']
    assert_equal 3, result.connection['asn_number']
  end

  def test_ipwho_result_with_null_location_fields
    result = Geocoder.search('8.8.8.8').first
    assert_equal 'US', result.country_code
    assert_nil result.city
    assert_nil result.state
    assert_nil result.state_code
    assert_nil result.postal_code
    assert_equal 'United States', result.address
  end

  def test_ipwho_null_coordinates_stay_nil
    result = Geocoder::Result::Ipwho.new(
      'geoLocation' => { 'latitude' => nil, 'longitude' => nil }
    )
    assert_equal [nil, nil], result.coordinates
  end

  def test_ipwho_integer_coordinates_become_floats
    result = Geocoder::Result::Ipwho.new(
      'geoLocation' => { 'latitude' => 35, 'longitude' => 105 }
    )
    assert_instance_of Float, result.latitude
    assert_instance_of Float, result.longitude
  end

  def test_ipwho_missing_sections_do_not_raise
    result = Geocoder::Result::Ipwho.new('ip' => '203.0.113.1', 'currency' => nil)
    assert_nil result.city
    assert_nil result.time_zone
    assert_equal({}, result.currency)
    assert_equal '', result.address
  end

  def test_ipwho_lookup_loopback_address
    result = Geocoder.search('127.0.0.1').first
    assert_equal '127.0.0.1', result.ip
    assert_equal 'RD', result.country_code
  end

  def test_ipwho_lookup_private_address
    result = Geocoder.search('172.19.0.1').first
    assert_equal '172.19.0.1', result.ip
    assert_equal 'RD', result.country_code
  end

  def test_ipwho_returns_no_results_when_unsuccessful
    # 'no results' isn't an IP address, so Geocoder.search would use a street lookup
    assert_equal [], Geocoder::Lookup::Ipwho.new.search('no results')
  end

  def test_ipwho_query_url
    query = Geocoder::Query.new('8.8.8.8')
    assert_equal 'https://api.ipwho.org/ip/8.8.8.8?api_key=abc123', query.url
  end

  def test_ipwho_cache_key_does_not_contain_api_key
    lookup = Geocoder::Lookup.get(:ipwho)
    key = lookup.send(:cache_key, Geocoder::Query.new('8.8.8.8'))
    assert_not_match(/abc123/, key)
    assert_match(/8\.8\.8\.8/, key)
  end

  def test_ipwho_requires_api_key
    Geocoder.configure(api_key: nil)
    # a new object, because the shared one may hold a cache from another test,
    # and a cached response skips the API key check
    assert_raises Geocoder::ConfigurationError do
      Geocoder::Lookup::Ipwho.new.search('8.8.8.8')
    end
  end

  def test_ipwho_raises_on_http_errors
    Geocoder.configure(always_raise: :all)
    lookup = Geocoder::Lookup.get(:ipwho)
    {
      '401' => Geocoder::InvalidApiKey,
      '403' => Geocoder::RequestDenied,
      '429' => Geocoder::OverQueryLimitError,
      '503' => Geocoder::ServiceUnavailable
    }.each do |code, error|
      assert_raises error do
        lookup.send(:check_response_for_errors!, MockHttpResponse.new(code: code))
      end
    end
  end
end
