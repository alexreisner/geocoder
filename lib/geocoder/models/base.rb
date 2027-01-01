module Geocoder

  ##
  # Methods for invoking Geocoder in a model.
  #
  module Model
    module Base

      def geocoder_options
        if defined?(@geocoder_options)
          @geocoder_options
        elsif superclass.respond_to?(:geocoder_options)
          superclass.geocoder_options || { }
        else
          { }
        end
      end

      def geocoded_by
        fail
      end

      def reverse_geocoded_by
        fail
      end

      private # ----------------------------------------------------------------

      def geocoder_init(options)
        unless defined?(@geocoder_options)
          @geocoder_options = {}
          require "geocoder/stores/#{geocoder_file_name}"
          include Geocoder::Store.const_get(geocoder_module_name)
        end
        merge_geocoder_options(options)
      end

      ##
      # Store the options of a geocoded_by or reverse_geocoded_by call. A model
      # can have both, and the second must not drop what the first was given.
      #
      def merge_geocoder_options(options)
        @geocoder_options.merge!(options) do |key,old,new|
          # one setting for the whole model: keep it if not given again
          [:units, :method].include?(key) && new.nil? ? old : new
        end
        # settings for the lookup can differ, so also keep each call's own
        key = options[:reverse_geocode] ? :reverse_geocode_options : :geocode_options
        @geocoder_options[key] = options
      end
    end
  end
end
