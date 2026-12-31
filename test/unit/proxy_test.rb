# encoding: utf-8
require 'test_helper'

class ProxyTest < GeocoderTestCase

  def test_uses_proxy_when_specified
    Geocoder.configure(:http_proxy => 'localhost')
    Geocoder.configure(:use_https => false)
    lookup = Geocoder::Lookup::Bing.new
    assert lookup.send(:http_client).proxy_class?
  end

  def test_doesnt_use_proxy_when_not_specified
    lookup = Geocoder::Lookup::Bing.new
    assert !lookup.send(:http_client).proxy_class?
  end

  def test_exception_raised_on_bad_proxy_url
    Geocoder.configure(:http_proxy => ' \\_O< Quack Quack')
    Geocoder.configure(:use_https => false)
    assert_raise Geocoder::ConfigurationError do
      Geocoder::Lookup::Bing.new.send(:http_client)
    end
  end

  def test_accepts_proxy_with_http_protocol
    Geocoder.configure(:http_proxy => 'http://localhost')
    Geocoder.configure(:use_https => false)
    lookup = Geocoder::Lookup::Bing.new
    assert lookup.send(:http_client).proxy_class?
  end

  def test_accepts_proxy_with_https_protocol
    Geocoder.configure(:https_proxy => 'https://localhost')
    Geocoder.configure(:use_https => true)
    lookup = Geocoder::Lookup::Google.new
    assert lookup.send(:http_client).proxy_class?
  end

  def test_uses_proxy_host_and_port_when_scheme_differs_from_protocol
    Geocoder.configure(:https_proxy => 'http://localhost:3128')
    Geocoder.configure(:use_https => true)
    client = Geocoder::Lookup::Google.new.send(:http_client)
    assert_equal ['localhost', 3128], [client.proxy_address, client.proxy_port]
  end

  def test_accepts_proxy_host_starting_with_protocol_name
    Geocoder.configure(:http_proxy => 'http-proxy.example.com:3128')
    Geocoder.configure(:use_https => false)
    client = Geocoder::Lookup::Bing.new.send(:http_client)
    assert_equal ['http-proxy.example.com', 3128], [client.proxy_address, client.proxy_port]
  end
end
