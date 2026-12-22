# frozen_string_literal: true

require 'geocoder/lookups/base'
require 'geocoder/results/mapricot'

module Geocoder
  module Lookup
    class Mapricot < Base
      def name
        'Mapricot'
      end

      def required_api_key_parts
        ['api_key']
      end

      def supported_protocols
        [:https]
      end

      private

      def configuration
        config = super
        headers = config.http_headers.reject { |key, _| key.to_s.downcase == 'authorization' }
        config[:http_headers] = headers.merge('Authorization' => "Bearer #{config.api_key}")
        config[:basic_auth] = {}
        config
      end

      def base_query_url(query)
        endpoint = query.reverse_geocode? ? 'reverse' : 'search'
        "https://api.mapricot.com/geocoding/v1/#{endpoint}?"
      end

      def query_url_params(query)
        params = {
          lang: query.language || configuration.language,
          limit: query.options[:limit]
        }

        if query.reverse_geocode?
          params[:lat], params[:lon] = query.coordinates
        else
          params[:q] = query.sanitized_text
        end

        params.merge(super)
      end

      def results(query)
        doc = fetch_data(query)
        return [] unless doc.is_a?(Hash) && doc['results'].is_a?(Array)

        doc['results'].map { |result| result.merge('attribution' => doc['attribution']) }
      end

      def check_response_for_errors!(response)
        case response.code.to_i
        when 401
          raise_error(Geocoder::InvalidApiKey) || Geocoder.log(:warn, 'Mapricot API error: 401 Unauthorized')
        when 403
          raise_error(Geocoder::RequestDenied) || Geocoder.log(:warn, 'Mapricot API error: 403 Forbidden')
        else
          super
        end
      end
    end
  end
end
