require 'geocoder/lookups/base'
require 'geocoder/results/ipwho'

module Geocoder::Lookup
  class Ipwho < Base

    def name
      'IPWho'
    end

    def required_api_key_parts
      ['key']
    end

    # an API key is required, so don't offer plain HTTP
    def supported_protocols
      [:https]
    end

    private # ---------------------------------------------------------------

    def base_query_url(query)
      "#{protocol}://api.ipwho.org/ip/#{query.sanitized_text}?"
    end

    def query_url_params(query)
      # "api_key" contains "key", so the base class leaves it out of cache keys
      {
        api_key: configuration.api_key
      }.merge(super)
    end

    def results(query)
      # don't look up a loopback or private address, just return the stored result
      return [reserved_result(query.text)] if query.internal_ip_address?

      doc = fetch_data(query)
      return [] unless doc.is_a?(Hash) and doc['success'] == true and doc['data'].is_a?(Hash)

      [doc['data']]
    end

    def reserved_result(ip)
      {
        'ip' => ip,
        'geoLocation' => {
          'country' => 'Reserved',
          'countryCode' => 'RD'
        }
      }
    end

    # authentication errors are 401 or 403 with a body such as {"error": "invalid_api_key"}
    def check_response_for_errors!(response)
      case response.code.to_i
      when 401
        raise_error(Geocoder::InvalidApiKey) ||
          Geocoder.log(:warn, 'IPWho API error: 401 missing or invalid API key')
      when 403
        raise_error(Geocoder::RequestDenied) ||
          Geocoder.log(:warn, 'IPWho API error: 403 request denied, check the plan of your API key')
      else
        super(response)
      end
    end
  end
end
