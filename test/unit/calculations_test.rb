# encoding: utf-8
require 'test_helper'

class CalculationsTest < GeocoderTestCase
  def setup
    Geocoder.configure(
      :units => :mi,
      :distances => :linear
    )
  end

  # --- degree distance ---

  def test_longitude_degree_distance_at_equator
    assert_equal 69, Geocoder::Calculations.longitude_degree_distance(0).round
  end

  def test_longitude_degree_distance_at_new_york
    assert_equal 53, Geocoder::Calculations.longitude_degree_distance(40).round
  end

  def test_longitude_degree_distance_at_north_pole
    assert_equal 0, Geocoder::Calculations.longitude_degree_distance(89.98).round
  end


  # --- distance between ---

  def test_distance_between_opposite_points
    half_circumference = Math::PI * Geocoder::Calculations.earth_radius(:km)
    [[-81.3, -29], [6.9, 79.9], [51.5, -0.1], [0, 0], [90, 0]].each do |lat, lon|
      distance = Geocoder::Calculations.distance_between(
        [lat, lon], [-lat, lon + 180], :units => :km
      )
      assert_in_delta half_circumference, distance, 1E-3
    end
  end

  def test_distance_between_in_miles
    assert_equal 69, Geocoder::Calculations.distance_between([0,0], [0,1]).round
    la_to_ny = Geocoder::Calculations.distance_between([34.05,-118.25], [40.72,-74]).round
    assert (la_to_ny - 2444).abs < 10
  end

  def test_distance_between_in_kilometers
    assert_equal 111, Geocoder::Calculations.distance_between([0,0], [0,1], :units => :km).round
    la_to_ny = Geocoder::Calculations.distance_between([34.05,-118.25], [40.72,-74], :units => :km).round
    assert (la_to_ny - 3942).abs < 10
  end

  def test_distance_between_in_nautical_miles
    assert_equal 60, Geocoder::Calculations.distance_between([0,0], [0,1], :units => :nm).round
    la_to_ny = Geocoder::Calculations.distance_between([34.05,-118.25], [40.72,-74], :units => :nm).round
    assert (la_to_ny - 2124).abs < 10
  end


  # --- geographic center ---

  def test_geographic_center_with_arrays
    assert_equal [0.0, 0.5],
      Geocoder::Calculations.geographic_center([[0,0], [0,1]])
    assert_equal [0.0, 1.0],
      Geocoder::Calculations.geographic_center([[0,0], [0,1], [0,2]])
  end

  def test_geographic_center_with_mixed_arguments
    p1 = [0, 0]
    p2 = PlaceReverseGeocoded.new("Some Cold Place", 0, 1)
    assert_equal [0.0, 0.5], Geocoder::Calculations.geographic_center([p1, p2])
  end

  def test_geographic_center_ignores_objects_without_coordinates
    p1 = [0, 0]
    p2 = PlaceReverseGeocoded.new("Nowhere", nil, nil)
    p3 = PlaceReverseGeocoded.new("Some Cold Place", 0, 1)
    assert_equal [0.0, 0.5],
      Geocoder::Calculations.geographic_center([p1, p2, "no results", p3])
  end


  # --- bounding box ---

  def test_bounding_box_calculation_in_miles
    center = [51, 7] # Cologne, DE
    radius = 10 # miles
    corners = [50.86, 6.77, 51.14, 7.23]
    assert_equal corners.map{ |i| (i * 100).round },
      Geocoder::Calculations.bounding_box(center, radius).map{ |i| (i * 100).round }
  end

  def test_bounding_box_calculation_in_kilometers
    center = [51, 7] # Cologne, DE
    radius = 111 # kilometers (= 1 degree latitude)
    corners = [50, 5.41, 52, 8.59]
    assert_equal corners.map{ |i| (i * 100).round },
      Geocoder::Calculations.bounding_box(center, radius, :units => :km).map{ |i| (i * 100).round }
  end

  def test_bounding_box_contains_the_whole_circle
    center = [69.65, 18.96] # Tromso, NO
    radius = 1000 # kilometers
    box = Geocoder::Calculations.bounding_box(center, radius, :units => :km)
    east = Geocoder::Calculations.endpoint(center, 65, radius, :units => :km)
    west = Geocoder::Calculations.endpoint(center, -65, radius, :units => :km)
    assert_operator east[1], :<, box[3]
    assert_operator west[1], :>, box[1]
  end

  def test_bounding_box_contains_every_longitude_around_a_pole
    [[89, 20], [-89, 20]].each do |center|
      box = Geocoder::Calculations.bounding_box(center, 200, :units => :km)
      assert_equal [-160.0, 200.0], [box[1], box[3]]
    end
  end

  def test_bounding_box_calculation_with_object
    center = [51, 7] # Cologne, DE
    radius = 10 # miles
    corners = [50.86, 6.77, 51.14, 7.23]
    obj = PlaceReverseGeocoded.new("Cologne", center[0], center[1])
    assert_equal corners.map{ |i| (i * 100).round },
      Geocoder::Calculations.bounding_box(obj, radius).map{ |i| (i * 100).round }
  end

  def test_bounding_box_calculation_with_address_string
    assert_nothing_raised do
      Geocoder::Calculations.bounding_box("4893 Clay St, San Francisco, CA", 50)
    end
  end

  # --- random point ---

  def test_random_point_within_radius
    20.times do
      center = [51, 7] # Cologne, DE
      radius = 10 # miles
      random_point = Geocoder::Calculations.random_point_near(center, radius)
      distance = Geocoder::Calculations.distance_between(center, random_point)
      assert distance <= radius
    end
  end

  def test_random_points_cover_the_whole_circle
    center = [60, 25]
    distances = (1..500).map do |seed|
      point = Geocoder::Calculations.random_point_near(center, 100, :units => :km, :seed => seed)
      assert Geocoder::Calculations.distance_between(center, point, :units => :km) <= 100
      due_east_or_west = [center[0], point[1]]
      Geocoder::Calculations.distance_between(center, due_east_or_west, :units => :km)
    end
    assert distances.max > 90, "Expected points up to 100 km east or west, but got #{distances.max}"
  end

  def test_random_point_near_180th_meridian
    (1..100).each do |seed|
      _, lon = Geocoder::Calculations.random_point_near([10, 179.9], 100, :seed => seed)
      assert lon.between?(-180, 180), "Expected a longitude from -180 to 180 but got #{lon}"
    end
  end

  # --- bearing ---

  def test_compass_points
    assert_equal "N",  Geocoder::Calculations.compass_point(0)
    assert_equal "N",  Geocoder::Calculations.compass_point(1.0)
    assert_equal "N",  Geocoder::Calculations.compass_point(360)
    assert_equal "N",  Geocoder::Calculations.compass_point(361)
    assert_equal "N",  Geocoder::Calculations.compass_point(-22)
    assert_equal "NW", Geocoder::Calculations.compass_point(-23)
    assert_equal "S",  Geocoder::Calculations.compass_point(180)
    assert_equal "S",  Geocoder::Calculations.compass_point(181)
  end

  def test_bearing_between
    bearings = {
      :n => 0,
      :e => 90,
      :s => 180,
      :w => 270
    }
    points = {
      :n => [41, -75],
      :e => [40, -74],
      :s => [39, -75],
      :w => [40, -76]
    }
    directions = [:n, :e, :s, :w]
    methods = [:linear, :spherical]

    methods.each do |m|
      directions.each_with_index do |d,i|
        opp = directions[(i + 2) % 4] # opposite direction
        b = Geocoder::Calculations.bearing_between(
          points[d], points[opp], :method => m)
        assert (b - bearings[opp]).abs < 1,
          "Bearing (#{m}) should be close to #{bearings[opp]} but was #{b}."
      end
    end
  end

  def test_linear_bearing_across_180_degrees_longitude
    assert_in_delta 90, Geocoder::Calculations.bearing_between([0,179], [0,-179], :method => :linear)
    assert_in_delta 270, Geocoder::Calculations.bearing_between([0,-179], [0,179], :method => :linear)
    assert_in_delta 45, Geocoder::Calculations.bearing_between([-1,179.5], [0,-179.5], :method => :linear)
  end

  def test_bearing_between_does_not_modify_options
    options = {}
    linear = Geocoder::Calculations.bearing_between([40, -74], [50, -85], options)
    assert_equal({}, options)
    Geocoder.configure(:distances => :spherical)
    spherical = Geocoder::Calculations.bearing_between([40, -74], [50, -85], options)
    assert_not_equal linear.round, spherical.round
    assert_nothing_raised do
      Geocoder::Calculations.bearing_between([40, -74], [50, -85], {}.freeze)
    end
  end

  def test_bearing_to_and_from_do_not_modify_options
    l = PlaceReverseGeocoded.new(*reverse_geocoded_object_params(:msg))
    options = {}.freeze
    assert_nothing_raised do
      l.bearing_to([50,-85], options)
      l.bearing_from([50,-85], options)
    end
  end

  def test_spherical_bearing_to
    l = PlaceReverseGeocoded.new(*reverse_geocoded_object_params(:msg))
    assert_equal 324, l.bearing_to([50,-85], :method => :spherical).round
  end

  def test_spherical_bearing_from
    l = PlaceReverseGeocoded.new(*reverse_geocoded_object_params(:msg))
    assert_equal 136, l.bearing_from([50,-85], :method => :spherical).round
  end

  def test_linear_bearing_from_and_to_are_exactly_opposite
    l = PlaceReverseGeocoded.new(*reverse_geocoded_object_params(:msg))
    assert_equal l.bearing_from([50,-86.1]), l.bearing_to([50,-86.1]) - 180
  end

  def test_extract_coordinates_when_integers
    coords = [-23, 47]
    l = PlaceReverseGeocoded.new("Madagascar", coords[0], coords[1])
    assert_equal coords.map(&:to_f), Geocoder::Calculations.extract_coordinates(l)
    assert_equal coords.map(&:to_f), Geocoder::Calculations.extract_coordinates(coords)
  end

  def test_extract_coordinates_when_strings
    coords = ["-23.1", "47.2"]
    l = PlaceReverseGeocoded.new("Madagascar", coords[0], coords[1])
    assert_equal coords.map(&:to_f), Geocoder::Calculations.extract_coordinates(l)
    assert_equal coords.map(&:to_f), Geocoder::Calculations.extract_coordinates(coords)
  end

  def test_extract_coordinates_when_nan
    result = Geocoder::Calculations.extract_coordinates([ nil, nil ])
    assert_nan_coordinates?(result)

    result = Geocoder::Calculations.extract_coordinates(nil)
    assert_nan_coordinates?(result)

    result = Geocoder::Calculations.extract_coordinates('')
    assert_nan_coordinates?(result)

    result = Geocoder::Calculations.extract_coordinates([ 'nix' ])
    assert_nan_coordinates?(result)

    o = Object.new
    result = Geocoder::Calculations.extract_coordinates(o)
    assert_nan_coordinates?(result)
  end

  def test_coordinates_present
    assert Geocoder::Calculations.coordinates_present?(3.23)
    assert !Geocoder::Calculations.coordinates_present?(nil)
    assert !Geocoder::Calculations.coordinates_present?(Geocoder::Calculations::NAN)
    assert !Geocoder::Calculations.coordinates_present?(3.23, nil)
  end

  # --- endpoint ---

  def test_endpoint
    startpoint = [45.0906, 7.6596]
    [[30, 10], [120, 50], [225, 75], [359, 100]].each do |heading, distance|
      endpoint = Geocoder::Calculations.endpoint(startpoint, heading, distance)
      assert_in_delta distance,
        Geocoder::Calculations.distance_between(startpoint, endpoint), 1E-5
      assert_in_delta heading,
        Geocoder::Calculations.bearing_between(startpoint, endpoint, :method => :spherical), 1E-2
    end
  end

  def test_endpoint_across_180th_meridian
    lat, lon = Geocoder::Calculations.endpoint([0, 179], 90, 500, :units => :km)
    assert_in_delta 0, lat, 1E-9
    assert_in_delta(-176.5034, lon, 1E-4)

    lat, lon = Geocoder::Calculations.endpoint([0, -179], 270, 500, :units => :km)
    assert_in_delta 0, lat, 1E-9
    assert_in_delta 176.5034, lon, 1E-4
  end

  private # ------------------------------------------------------------------

  def assert_nan_coordinates?(value)
    assert value.is_a?(Array) &&
      value.size == 2 &&
      value[0].nan? &&
      value[1].nan?,
      "Expected value to be [NaN, NaN] but was #{value}"
  end
end
