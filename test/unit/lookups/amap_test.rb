# encoding: utf-8
require 'test_helper'

class AmapTest < GeocoderTestCase

  def setup
    super
    Geocoder.configure(lookup: :amap)
    set_api_key!(:amap)
  end

  def test_amap_coordinates_from_street_number
    result = Geocoder.search([45.423733, -75.676333]).first
    assert_equal [45.426723, -75.680763], result.coordinates
  end

  def test_amap_coordinates_from_intersection
    result = Geocoder::Result::Amap.new("roadinters" => [{"location" => "121.5,31.2"}])
    assert_equal [31.2, 121.5], result.coordinates
  end

  def test_amap_street_and_number_from_street_number
    result = Geocoder::Result::Amap.new(
      "neighborhood" => {"name" => []},
      "township" => [],
      "streetNumber" => {"street" => "世纪大道", "number" => "1号"}
    )
    assert_equal "世纪大道", result.street
    assert_equal "1号", result.street_number
  end
end
