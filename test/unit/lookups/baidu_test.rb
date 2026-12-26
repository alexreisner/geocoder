# encoding: utf-8
require 'test_helper'

class BaiduTest < GeocoderTestCase

  def test_baidu_result_coordinates
    Geocoder.configure(lookup: :baidu)
    set_api_key!(:baidu)
    result = Geocoder.search('Shanghai Pearl Tower').first
    assert_equal [40.056885091681, 116.30814954222], result.coordinates
  end

  def test_baidu_no_results
    Geocoder.configure(lookup: :baidu)
    set_api_key!(:baidu)
    assert_equal [], Geocoder.search('no results')
  end

  def test_baidu_ip_result_coordinates
    Geocoder.configure(ip_lookup: :baidu_ip)
    set_api_key!(:baidu_ip)
    result = Geocoder.search('202.198.16.3').first
    assert_equal [39.92998578, 116.39564504], result.coordinates
  end

  def test_baidu_ip_no_results
    Geocoder.configure(ip_lookup: :baidu_ip)
    set_api_key!(:baidu_ip)
    assert_equal [], Geocoder.search('no results', ip_address: true)
  end
end
