# frozen_string_literal: true

require 'geocoder/results/base'

module Geocoder
  module Result
    class Mapricot < Base
      def coordinates
        [data['lat'], data['lon']]
      end

      def address(_format = :full)
        data['label']
      end

      def house_number
        address_components['houseNumber']
      end

      def street
        address_components['street']
      end

      def city
        address_components['locality']
      end

      def county
        address_components['county']
      end

      def state
        address_components['region']
      end

      def state_code
        address_components['regionCode']
      end

      def postal_code
        address_components['postalCode']
      end

      def country
        address_components['country']
      end

      def country_code
        address_components['countryCode']
      end

      def attribution
        data['attribution']
      end

      private

      def address_components
        data['address'] || {}
      end
    end
  end
end
