require 'geocoder/results/base'

module Geocoder::Result
  class Mailwoman < Base
    def coordinates
      coords = geometry['coordinates']
      if coords.is_a?(Array) && coords.length >= 2
        [coords[1].to_f, coords[0].to_f]
      elsif !@data['lat'].nil? && !@data['lon'].nil?
        [@data['lat'].to_f, @data['lon'].to_f]
      else
        []
      end
    end

    def altitude
      coords = geometry['coordinates']
      coords.is_a?(Array) && coords.length >= 3 ? coords[2].to_f : nil
    end

    def address(_format = :full)
      if properties['display_name']
        properties['display_name'].to_s
      else
        hierarchy.map { |h| h['name'] }.compact.reject(&:empty?).uniq.join(', ')
      end
    end

    def street_address
      return unless street
      return street unless house_number

      "#{house_number} #{street}"
    end

    def house_number
      components['house_number']
    end

    def street
      components['street']
    end

    def unit
      components['unit']
    end

    def venue
      components['venue']
    end

    def neighborhood
      components['dependent_locality'] || hierarchy_name('neighbourhood', 'neighborhood', 'borough')
    end
    alias_method :neighbourhood, :neighborhood

    def city
      (components['locality'] || hierarchy_name('locality', 'localadmin') || '').to_s
    end

    def county
      (components['subregion'] || hierarchy_name('county', 'macrocounty') || '').to_s
    end

    def state
      (components['region'] || hierarchy_name('region') || '').to_s
    end

    def state_code
      ''
    end

    def postal_code
      (components['postcode'] || hierarchy_name('postalcode') || '').to_s
    end

    def country
      (components['country'] || hierarchy_name('country') || components['country_code'] || hierarchy_country_code || '').to_s
    end

    def country_code
      (components['country_code'] || hierarchy_country_code || '').to_s
    end

    def place_id
      properties['place_id'] || (hierarchy.first && hierarchy.first['id'])
    end

    def placetype
      properties['placetype'] || (hierarchy.first && hierarchy.first['placetype'])
    end

    def collection_id
      properties['collection_id']
    end

    def score
      properties['score']
    end

    def placement
      properties['placement']
    end

    def source
      properties['source']
    end

    def license
      properties['license']
    end

    def attribution
      properties['attribution']
    end

    def kind
      properties['kind']
    end

    def containment
      @data['containment']
    end

    def hierarchy
      @data['hierarchy'].is_a?(Array) ? @data['hierarchy'] : []
    end

    def geometry
      @data['geometry'].is_a?(Hash) ? @data['geometry'] : {}
    end

    def properties
      @data['properties'].is_a?(Hash) ? @data['properties'] : {}
    end

    def components
      properties['components'].is_a?(Hash) ? properties['components'] : {}
    end

    private

    def hierarchy_name(*placetypes)
      placetypes.each do |pt|
        entry = hierarchy.find { |h| h.is_a?(Hash) && h['placetype'] == pt }
        return entry['name'] if entry && entry['name']
      end
      nil
    end

    def hierarchy_country_code
      entry = hierarchy.find { |h| h.is_a?(Hash) && h['country'] && !h['country'].to_s.empty? }
      entry && entry['country']
    end
  end
end
