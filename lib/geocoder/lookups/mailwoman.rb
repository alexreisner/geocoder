require 'geocoder/lookups/base'
require 'geocoder/results/mailwoman'

module Geocoder::Lookup
  class Mailwoman < Base
    def name
      'Mailwoman'
    end

    def supported_protocols
      [:http, :https]
    end

    private # ---------------------------------------------------------------

    def configured_host
      (configuration[:host] || configuration[:endpoint] || 'localhost:9895').to_s.sub(%r{/+\z}, '')
    end

    def base_query_url(query)
      method = query.reverse_geocode? ? 'reverse' : 'search'
      "#{protocol}://#{configured_host}/#{method}?"
    end

    def http_headers
      headers = configuration.http_headers.dup
      if configuration.api_key && !headers.keys.any? { |k| k.to_s.casecmp('x-api-key').zero? }
        headers['X-API-Key'] = configuration.api_key
      end
      headers
    end

    def query_url_params(query)
      if query.reverse_geocode?
        lat, lon = query.coordinates
        params = {
          lat: lat,
          lon: lon,
          layers: format_list_param(query.options[:layers]),
          limit: query.options[:limit]
        }
      else
        params = {
          q: query.sanitized_text,
          f: 'json',
          limit: query.options[:limit],
          bbox: format_list_param(query.options[:bbox]),
          profile: query.options[:profile],
          position_preference: query.options[:position_preference]
        }
      end

      params.merge(super)
    end

    def format_list_param(value)
      value.is_a?(Array) ? value.join(',') : value
    end

    def results(query)
      return [] unless (doc = fetch_data(query))
      return [] unless doc.is_a?(Hash)
      return [] if doc['error']

      if doc['type'] == 'FeatureCollection'
        features = doc['features']
        return features.is_a?(Array) ? features : []
      end

      if doc['hierarchy'].is_a?(Array)
        return doc['hierarchy'].empty? ? [] : [doc]
      end

      []
    end

    def check_response_for_errors!(response)
      if response.code.to_i == 403
        raise_error(Geocoder::RequestDenied) ||
          Geocoder.log(:warn, 'Geocoding API error: 403 Forbidden')
      else
        super(response)
      end
    end
  end
end
