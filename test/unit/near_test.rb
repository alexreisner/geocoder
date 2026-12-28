# encoding: utf-8
require 'test_helper'
require 'arel'

class NearTest < GeocoderTestCase

  def test_near_scope_options_includes_bounding_box_condition
    omit("Not applicable to unextended SQLite") if using_unextended_sqlite?

    result = PlaceWithCustomResultsHandling.send(:near_scope_options, 1.0, 2.0, 5)
    table_name = PlaceWithCustomResultsHandling.table_name
    assert_match(/#{table_name}.latitude BETWEEN 0.9276\d* AND 1.0723\d* AND #{table_name}.longitude BETWEEN 1.9276\d* AND 2.0723\d* AND /, result[:conditions][0])
  end

  def test_near_scope_options_looks_across_180_longitude_from_the_west
    result = Place.send(:near_scope_options, 0.0, 179.9, 50, :units => :km)
    assert_match(/longitude BETWEEN -180.54\d* AND -179.65\d*/, result[:conditions][0])
  end

  def test_near_scope_options_looks_across_180_longitude_from_the_east
    result = Place.send(:near_scope_options, 0.0, -179.9, 50, :units => :km)
    assert_match(/longitude BETWEEN 179.65\d* AND 180.54\d*/, result[:conditions][0])
  end

  def test_near_scope_options_does_not_change_given_options
    options = {:units => :km}.freeze
    assert_nothing_raised { Place.send(:near_scope_options, 1.0, 2.0, 5, options) }
  end

  def test_nearbys_does_not_change_given_options
    place = Class.new(PlaceReverseGeocoded){ def self.near(*args); args; end }.new("Madison Square Garden", 40.75, -73.99)
    place.id = 1
    assert_equal [place, 5, {:units => :km, :exclude => place}], place.nearbys(5, {:units => :km}.freeze)
  end

  def test_near_scope_options_includes_radius_condition
    omit("Not applicable to unextended SQLite") if using_unextended_sqlite?

    result = Place.send(:near_scope_options, 1.0, 2.0, 5)
    assert_match(/BETWEEN \? AND \?$/, result[:conditions][0])
  end

  def test_near_scope_options_includes_radius_column_max_radius
    omit("Not applicable to unextended SQLite") if using_unextended_sqlite?

    result = Place.send(:near_scope_options, 1.0, 2.0, :radius_column)
    assert_match(/BETWEEN \? AND radius_column$/, result[:conditions][0])
  end

  def test_near_scope_options_includes_radius_column_max_radius_arel
    omit("Not applicable to unextended SQLite") if using_unextended_sqlite?

    result = Place.send(:near_scope_options, 1.0, 2.0, Arel.sql('CASE WHEN TRUE THEN radius_column ELSE 0 END'))
    assert_match(/BETWEEN \? AND CASE WHEN TRUE THEN radius_column ELSE 0 END$/, result[:conditions][0])
  end

  def test_near_scope_options_includes_radius_default_min_radius
    omit("Not applicable to unextended SQLite") if using_unextended_sqlite?

    result = Place.send(:near_scope_options, 1.0, 2.0, 5)

    assert_equal(0, result[:conditions][1])
    assert_equal(5, result[:conditions][2])
  end

  def test_near_scope_options_includes_radius_custom_min_radius
    omit("Not applicable to unextended SQLite") if using_unextended_sqlite?

    result = Place.send(:near_scope_options, 1.0, 2.0, 5, :min_radius => 3)

    assert_equal(3, result[:conditions][1])
    assert_equal(5, result[:conditions][2])
  end

  def test_near_scope_options_includes_radius_bogus_min_radius
    omit("Not applicable to unextended SQLite") if using_unextended_sqlite?

    result = Place.send(:near_scope_options, 1.0, 2.0, 5, :min_radius => 'bogus')

    assert_equal(0, result[:conditions][1])
    assert_equal(5, result[:conditions][2])
  end

  def test_near_scope_options_with_defaults
    result = PlaceWithCustomResultsHandling.send(:near_scope_options, 1.0, 2.0, 5)

    assert_match(/AS distance/, result[:select])
    assert_match(/AS bearing/, result[:select])
    assert_no_consecutive_comma(result[:select])
  end

  def test_near_scope_options_with_no_distance
    result = PlaceWithCustomResultsHandling.send(:near_scope_options, 1.0, 2.0, 5, :select_distance => false)

    assert_no_match(/AS distance/, result[:select])
    assert_match(/AS bearing/, result[:select])
    assert_no_match(/distance/, result[:condition])
    assert_no_match(/distance/, result[:order])
    assert_no_consecutive_comma(result[:select])
  end

  def test_near_scope_options_with_no_bearing
    result = PlaceWithCustomResultsHandling.send(:near_scope_options, 1.0, 2.0, 5, :select_bearing => false)

    assert_match(/AS distance/, result[:select])
    assert_no_match(/AS bearing/, result[:select])
    assert_no_consecutive_comma(result[:select])
  end

  def test_near_scope_options_with_custom_distance_column
    result = PlaceWithCustomResultsHandling.send(:near_scope_options, 1.0, 2.0, 5, :distance_column => 'calculated_distance')

    assert_no_match(/AS distance/, result[:select])
    assert_match(/AS calculated_distance/, result[:select])
    distance = PlaceWithCustomResultsHandling.distance_sql(1.0, 2.0)
    assert_equal Arel.sql(distance).asc, result[:order]
    assert_no_consecutive_comma(result[:select])
  end

  def test_near_preserves_distance_order_when_active_record_replaces_the_select
    omit("Requires a database connection") unless PlaceReverseGeocoded.respond_to?(:near)

    PlaceReverseGeocoded.transaction do
      farther = PlaceReverseGeocoded.new("Farther", 40.05, -74.0)
      closer = PlaceReverseGeocoded.new("Closer", 40.01, -74.0)
      farther.save!
      closer.save!

      places = PlaceReverseGeocoded.near([40.0, -74.0], 10)
      assert_equal ["Closer", "Farther"], places.pluck(:name)
      assert_equal [closer.id, farther.id], places.ids
      assert_equal [farther.id], places.reverse_order.limit(1).ids
      assert_equal 1, places.limit(1).count(:all)
      raise ActiveRecord::Rollback
    end
  end

  def test_near_scope_options_respects_explicit_order
    ["name DESC", nil, false].each do |order|
      result = Place.near_scope_options(1.0, 2.0, 5, :order => order)
      assert_equal order, result[:order]
    end
  end

  def test_near_scope_options_with_custom_bearing_column
    result = PlaceWithCustomResultsHandling.send(:near_scope_options, 1.0, 2.0, 5, :bearing_column => 'calculated_bearing')

    assert_no_match(/AS bearing/, result[:select])
    assert_match(/AS calculated_bearing/, result[:select])
    assert_no_consecutive_comma(result[:select])
  end

  private

  def assert_no_consecutive_comma(string)
    assert_no_match(/, *,/, string, "two consecutive commas")
  end

  def using_unextended_sqlite?
    ENV['DB'] == 'sqlite' && ENV['USE_SQLITE_EXT'] != '1'
  end
end
