# frozen_string_literal: true

require 'test_helper'

class MapricotTest < GeocoderTestCase
  def setup
    super
    Geocoder.configure(lookup: :mapricot, mapricot: { api_key: 'mapricot-test-key' })
  end

  def test_forward_geocoding
    result = Geocoder.search('10 Downing Street, London').first
    assert_equal [51.50333, -0.127603], result.coordinates
    assert_equal '10 Downing Street, London, England, United Kingdom', result.address
    assert_equal '10', result.house_number
    assert_equal 'Downing Street', result.street
    assert_equal 'London', result.city
    assert_equal 'London', result.state
    assert_nil result.state_code
    assert_equal 'SW1A 2AA', result.postal_code
    assert_equal 'United Kingdom', result.country
    assert_equal 'GB', result.country_code
    assert_equal 'openstreetmap', result.attribution.first['source']
    assert_equal result.attribution, result.data['attribution']
  end

  def test_reverse_geocoding
    result = Geocoder.search([40.75051, -73.993515]).first
    assert_equal [40.75079, -73.993256], result.coordinates
    assert_equal '2 Penn Plaza, New York, NY, USA', result.address
    assert_equal 'NY', result.state_code
    assert_equal 'US', result.country_code
  end

  def test_no_results
    assert_equal [], Geocoder.search('no results')
  end

  def test_forward_query_url
    query = Geocoder::Query.new('Paris, France', language: 'fr', limit: 2,
      params: { country: 'FR', focus: '48.85,2.35' })
    url = Geocoder::Lookup.get(:mapricot).query_url(query)
    assert_equal 'https://api.mapricot.com/geocoding/v1/search?country=FR&focus=48.85%2C2.35&lang=fr&limit=2&q=Paris%2C+France', url
  end

  def test_reverse_query_url
    query = Geocoder::Query.new([40.75051, -73.993515], language: 'en', limit: 1)
    url = Geocoder::Lookup.get(:mapricot).query_url(query)
    assert_equal 'https://api.mapricot.com/geocoding/v1/reverse?lang=en&lat=40.75051&limit=1&lon=-73.993515', url
  end

  def test_authentication_header
    require 'webmock/test_unit'
    WebMock.enable!
    Geocoder.configure(http_headers: { 'X-Test' => 'preserved' })
    lookup = Geocoder::Lookup.get(:mapricot)
    query = Geocoder::Query.new('Paris')
    stub = WebMock.stub_request(:get, lookup.query_url(query))
      .with(headers: { 'Authorization' => 'Bearer mapricot-test-key', 'X-Test' => 'preserved' })
      .to_return(status: 200)
    lookup.send(:actual_make_api_request, query)
    assert_requested(stub)
    assert_equal({ 'X-Test' => 'preserved' }, Geocoder.config.http_headers)
    assert_not_match(/mapricot-test-key/, lookup.query_url(query))
  ensure
    WebMock.reset!
    WebMock.disable!
  end

  def test_missing_api_key
    Geocoder.configure(mapricot: { api_key: nil })
    assert_raise(Geocoder::ConfigurationError) { Geocoder.search('Paris') }
  end

  def test_error_responses
    Geocoder.configure(always_raise: :all)
    lookup = Geocoder::Lookup.get(:mapricot)
    {
      400 => Geocoder::InvalidRequest,
      401 => Geocoder::InvalidApiKey,
      403 => Geocoder::RequestDenied,
      429 => Geocoder::OverQueryLimitError
    }.each do |code, error|
      assert_raise(error) { lookup.send(:check_response_for_errors!, MockHttpResponse.new(code: code)) }
    end
  end
end
