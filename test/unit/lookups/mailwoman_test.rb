# encoding: utf-8
require 'test_helper'
require 'geocoder/lookups/mailwoman'

class MailwomanTest < GeocoderTestCase

  def setup
    super
    Geocoder.configure(lookup: :mailwoman, mailwoman: {})
  end

  def test_forward_geocoding_result_attributes
    result = Geocoder.search('Madison Square Garden').first

    assert_equal 40.7505247, result.latitude
    assert_equal(-73.9935503, result.longitude)
    assert_equal [40.7505247, -73.9935503], result.coordinates
    assert_nil result.altitude
    assert_equal '4 Pennsylvania Plaza, New York, NY 10001, US', result.address
    assert_equal '4 Pennsylvania Plaza', result.street_address
    assert_equal '4', result.house_number
    assert_equal 'Pennsylvania Plaza', result.street
    assert_equal 'Madison Square Garden', result.venue
    assert_equal 'Midtown', result.neighborhood
    assert_equal 'Midtown', result.neighbourhood
    assert_equal 'New York', result.city
    assert_equal 'New York County', result.county
    assert_equal 'New York', result.state
    assert_equal 'New York', result.province
    assert_equal '', result.state_code
    assert_equal '10001', result.postal_code
    assert_equal 'US', result.country
    assert_equal 'US', result.country_code
    assert_equal 'wof:85977539', result.place_id
    assert_equal 'address', result.placetype
    assert_equal 'addresses', result.collection_id
    assert_equal 0.98, result.score
    assert_equal 'rooftop', result.placement
    assert_equal 'openaddresses:us/ny', result.source
    assert_equal 'CC0-1.0', result.license
    assert_equal 'address', result.kind
  end

  def test_forward_geocoding_3d_coordinates
    result = Geocoder::Result::Mailwoman.new(
      'type' => 'Feature',
      'geometry' => { 'type' => 'Point', 'coordinates' => [139.7671, 35.6812, 42.5] },
      'properties' => { 'display_name' => 'Tokyo Station', 'collection_id' => 'spatial-id' }
    )

    assert_equal [35.6812, 139.7671], result.coordinates
    assert_equal 35.6812, result.latitude
    assert_equal 139.7671, result.longitude
    assert_equal 42.5, result.altitude
  end

  def test_reverse_geocoding_result_attributes
    result = Geocoder.search([45.423733, -75.676333]).first

    assert_equal 45.423733, result.latitude
    assert_equal(-75.676333, result.longitude)
    assert_equal [45.423733, -75.676333], result.coordinates
    assert_equal 'Sandy Hill, Ottawa, Ontario, Canada', result.address
    assert_equal 'Sandy Hill', result.neighborhood
    assert_equal 'Ottawa', result.city
    assert_equal 'Ontario', result.state
    assert_equal '', result.state_code
    assert_equal '', result.postal_code
    assert_equal 'Canada', result.country
    assert_equal 'CA', result.country_code
    assert_equal 'polygon', result.containment
    assert_equal 4, result.hierarchy.length
    assert_equal 85869245, result.place_id
    assert_equal 'neighbourhood', result.placetype
  end

  def test_no_results
    assert_equal [], Geocoder.search('no results')
  end

  def test_default_host_and_https
    query = Geocoder::Query.new('Madison Square Garden')
    assert_match %r{\Ahttps://localhost:9895/search\?}, query.url
    assert_match(/f=json/, query.url)
    assert_match(/q=Madison\+Square\+Garden/, query.url)
  end

  def test_http_for_self_hosted_instance
    Geocoder.configure(use_https: false, mailwoman: { host: '127.0.0.1:9895' })
    query = Geocoder::Query.new('Madison Square Garden')
    assert_match %r{\Ahttp://127\.0\.0\.1:9895/search\?}, query.url
  end

  def test_custom_endpoint_trims_trailing_slash
    Geocoder.configure(use_https: false, mailwoman: { endpoint: 'geocoder.internal:9895/api/' })
    query = Geocoder::Query.new('Madison Square Garden')
    assert_match %r{\Ahttp://geocoder\.internal:9895/api/search\?}, query.url
  end

  def test_forward_query_options
    lookup = Geocoder::Lookup::Mailwoman.new
    url = lookup.query_url(
      Geocoder::Query.new(
        '4 Pennsylvania Plaza',
        limit: 5,
        bbox: [-74.1, 40.6, -73.8, 40.9],
        profile: 'legal',
        position_preference: 'rooftop'
      )
    )

    assert_match(/f=json/, url)
    assert_match(/q=4\+Pennsylvania\+Plaza/, url)
    assert_match(/limit=5/, url)
    assert_match(/bbox=-74\.1%2C40\.6%2C-73\.8%2C40\.9/, url)
    assert_match(/profile=legal/, url)
    assert_match(/position_preference=rooftop/, url)
  end

  def test_reverse_query_url_and_options
    lookup = Geocoder::Lookup::Mailwoman.new
    url = lookup.query_url(
      Geocoder::Query.new(
        [45.423733, -75.676333],
        layers: %w[locality region country],
        limit: 3
      )
    )

    assert_match %r{\Ahttps://localhost:9895/reverse\?}, url
    assert_no_match(/q=/, url)
    assert_no_match(/f=/, url)
    assert_match(/lat=45\.423733/, url)
    assert_match(/lon=-75\.676333/, url)
    assert_match(/layers=locality%2Cregion%2Ccountry/, url)
    assert_match(/limit=3/, url)
  end

  def test_api_key_sent_as_x_api_key_header
    Geocoder.configure(use_https: false, api_key: 'mw_secret_key')
    lookup = Geocoder::Lookup::Mailwoman.new

    require 'webmock/test_unit'
    WebMock.enable!
    stub = WebMock.stub_request(:get, 'http://localhost:9895/search?f=json&q=Madison+Square+Garden')
      .with(headers: { 'X-API-Key' => 'mw_secret_key' })
      .to_return(status: 200, body: '{"type":"FeatureCollection","features":[]}')

    lookup.send(:actual_make_api_request, Geocoder::Query.new('Madison Square Garden'))
    assert_requested(stub)
  ensure
    WebMock.reset!
    WebMock.disable!
  end

  def test_api_key_header_omitted_when_api_key_is_nil
    Geocoder.configure(api_key: nil)
    lookup = Geocoder::Lookup::Mailwoman.new
    assert_false lookup.send(:http_headers).key?('X-API-Key')
  end

  def test_explicit_x_api_key_header_not_overwritten_by_api_key
    Geocoder.configure(
      api_key: 'from_api_key',
      http_headers: { 'X-API-Key' => 'from_header' }
    )
    lookup = Geocoder::Lookup::Mailwoman.new
    assert_equal 'from_header', lookup.send(:http_headers)['X-API-Key']
  end

  def test_reverse_geocoding_empty_hierarchy_returns_empty_array
    lookup = Geocoder::Lookup::Mailwoman.new
    lookup.define_singleton_method(:fetch_data) do |_query|
      { 'lat' => 0.0, 'lon' => 0.0, 'containment' => 'approximate', 'hierarchy' => [] }
    end
    assert_equal [], lookup.search([0.0, 0.0])
  end

  def test_raises_on_http_errors
    Geocoder.configure(always_raise: :all)
    lookup = Geocoder::Lookup.get(:mailwoman)
    {
      '400' => Geocoder::InvalidRequest,
      '401' => Geocoder::RequestDenied,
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
