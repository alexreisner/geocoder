require 'geocoder/results/base'

module Geocoder::Result
  class Ipwho < Base

    # any location field can be null in the response, so nil is kept as nil
    # rather than turned into 0.0
    def coordinates
      [location['latitude'], location['longitude']].map { |value| value && value.to_f }
    end

    def address(format = :full)
      [city, state, country].reject { |s| s.to_s.empty? }.join(', ')
    end

    def city
      location['city']
    end

    def state
      location['region']
    end

    def state_code
      location['regionCode']
    end

    def postal_code
      location['postal_Code']
    end

    def country
      location['country']
    end

    def country_code
      location['countryCode']
    end

    # methods for fields specific to IPWho

    def ip
      @data['ip']
    end

    def continent
      location['continent']
    end

    def continent_code
      location['continentCode']
    end

    # radius in kilometres around the coordinates
    def accuracy_radius
      location['accuracy_radius']
    end

    def time_zone
      timezone['time_zone']
    end

    def timezone
      section('timezone')
    end

    def flag
      section('flag')
    end

    def currency
      section('currency')
    end

    def connection
      section('connection')
    end

    def security
      section('security')
    end

    private

    def location
      section('geoLocation')
    end

    def section(key)
      @data[key].is_a?(Hash) ? @data[key] : {}
    end
  end
end
