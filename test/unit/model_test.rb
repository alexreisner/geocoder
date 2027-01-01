# encoding: utf-8
require 'test_helper'

class ModelTest < GeocoderTestCase

  def test_geocode_with_block_runs_block
    e = PlaceWithCustomResultsHandling.new(*geocoded_object_params(:msg))
    e.geocode
    assert_match(/[0-9\.,\-]+/, e.coords_string)
  end

  def test_geocode_with_block_doesnt_auto_assign_coordinates
    e = PlaceWithCustomResultsHandling.new(*geocoded_object_params(:msg))
    e.geocode
    assert_nil e.latitude
    assert_nil e.longitude
  end

  def test_reverse_geocode_with_block_runs_block
    e = PlaceReverseGeocodedWithCustomResultsHandling.new(*reverse_geocoded_object_params(:msg))
    e.reverse_geocode
    assert_equal "US", e.country.upcase
  end

  def test_reverse_geocode_with_block_doesnt_auto_assign_address
    e = PlaceReverseGeocodedWithCustomResultsHandling.new(*reverse_geocoded_object_params(:msg))
    e.reverse_geocode
    assert_nil e.address
  end

  def test_units_and_method
    PlaceReverseGeocoded.reverse_geocoded_by :latitude, :longitude, method: :spherical, units: :km
    assert_equal :km,        PlaceReverseGeocoded.geocoder_options[:units]
    assert_equal :spherical, PlaceReverseGeocoded.geocoder_options[:method]
  end

  def test_params
    params = {incude: "cios2"}
    PlaceReverseGeocoded.reverse_geocoded_by :latitude, :longitude, params: params
    assert_equal params,     PlaceReverseGeocoded.geocoder_options[:params]
  end

  def test_ip_lookup
    PlaceReverseGeocoded.reverse_geocoded_by :latitude, :longitude, ip_lookup: :freegeoip
    assert_equal :freegeoip, PlaceReverseGeocoded.geocoder_options[:ip_lookup]
  end

  def test_reverse_geocoded_by_keeps_units_and_method_of_geocoded_by
    model = Class.new(Place) do
      geocoded_by :address, units: :km, method: :spherical
      reverse_geocoded_by :latitude, :longitude
    end
    place = model.new("Equator", "")
    place.latitude  = 0
    place.longitude = 0
    assert_equal 111, place.distance_to([0,1]).round
    assert_equal :spherical, model.geocoder_options[:method]
  end

  def test_last_given_units_are_used
    model = Class.new(Place) do
      geocoded_by :address, units: :km
      reverse_geocoded_by :latitude, :longitude, units: :nm
    end
    assert_equal :nm, model.geocoder_options[:units]
  end

  def test_geocode_uses_lookup_options_of_geocoded_by
    model = Class.new(Place) do
      geocoded_by :address, lookup: :google, language: :de, params: {region: "de"}
      reverse_geocoded_by :latitude, :longitude
    end
    place = model.new("Berlin", "Berlin")
    assert_equal({lookup: :google, ip_lookup: nil, language: :de, params: {region: "de"}},
      options_for_search { place.geocode })
    place.latitude, place.longitude = 52.5, 13.4
    assert_equal({lookup: nil, ip_lookup: nil, language: nil, params: nil},
      options_for_search { place.reverse_geocode })
  end

  def test_different_lookups_for_geocoded_by_and_reverse_geocoded_by
    [false, true].each do |reverse_first|
      model = Class.new(Place) do
        forward = lambda { geocoded_by :address, lookup: :google }
        reverse = lambda { reverse_geocoded_by :latitude, :longitude, lookup: lambda { |_| :photon } }
        (reverse_first ? [reverse, forward] : [forward, reverse]).each(&:call)
      end
      place = model.new("Berlin", "Berlin")
      assert_equal :google, options_for_search { place.geocode }[:lookup]
      place.latitude, place.longitude = 52.5, 13.4
      assert_equal :photon, options_for_search { place.reverse_geocode }[:lookup]
    end
  end


  private # ------------------------------------------------------------------

  ##
  # The options which are passed to Geocoder.search within the given block.
  #
  def options_for_search
    options = nil
    search = Geocoder.method(:search)
    Geocoder.define_singleton_method(:search) { |_, opts| options = opts; [] }
    yield
    options
  ensure
    Geocoder.define_singleton_method(:search, search)
  end
end
