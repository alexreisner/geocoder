require 'resolv'
module Geocoder
  class IpAddress < String
    PRIVATE_IPS = [
      '10.0.0.0/8',
      '172.16.0.0/12',
      '192.168.0.0/16',
      'fc00::/7',
    ].map { |ip| IPAddr.new(ip) }.freeze

    def initialize(ip)
      ip = ip.to_string if ip.is_a?(IPAddr)
      if ip.is_a?(Hash)
        super(**ip)
      else
        super(ip)
      end
    end

    def internal?
      loopback? || private?
    end

    def loopback?
      valid? and !!(raw_ip == "0.0.0.0" or raw_ip.match(/\A127\./) or IPAddr.new(raw_ip) == IPAddr.new("::1"))
    end

    def private?
      valid? && PRIVATE_IPS.any? { |ip| ip.include?(raw_ip) }
    end

    def valid?
      !!((raw_ip =~ Resolv::IPv4::Regex) || (raw_ip =~ Resolv::IPv6::Regex))
    end

    private

    def raw_ip
      self[/(?<=\[)(.*?)(?=\])/] || self
    end
  end
end
