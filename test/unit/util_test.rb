# frozen_string_literal: true

require 'test_helper'

class UtilTest < GeocoderTestCase
  def test_recursive_hash_merge
    h1 = { 'a' => 100, 'b' => 200, 'c' => { 'c1' => 12, 'c2' => 14 } }
    h2 = { 'b' => 254, 'c' => { 'c1' => 16, 'c3' => 94 } }
    Geocoder::Util.recursive_hash_merge(h1, h2)
    assert h1 == { 'a' => 100, 'b' => 254, 'c' => { 'c1' => 16, 'c2' => 14, 'c3' => 94 } }
  end

  def test_recursive_hash_merge_replaces_hash_with_non_hash
    h1 = { 'a' => { 'x' => 1 }, 'b' => { 'y' => 2 } }
    Geocoder::Util.recursive_hash_merge(h1, { 'a' => nil, 'b' => 5 })
    assert_equal({ 'a' => nil, 'b' => 5 }, h1)
  end
end
