# frozen_string_literal: true

module View
  module Game
    module RustSchedule
      def rust_obsolete_schedule
        rust_schedule = Hash.new { |h, k| h[k] = [] }
        obsolete_schedule = Hash.new { |h, k| h[k] = [] }

        @game.depot.trains.group_by(&:name).each_value do |trains|
          variants = trains.first.variants.reject { |_name, variant| variant[:ignore_rust_obsolete_schedule] }
          base_variant = variants.values.first

          variants.each do |name, variant|
            Array(variant[:rusts_on] || base_variant[:rusts_on]).each { |trigger| rust_schedule[trigger] |= [name] }
            Array(variant[:obsolete_on] || base_variant[:obsolete_on]).each { |trigger| obsolete_schedule[trigger] |= [name] }
          end
        end

        [rust_schedule, obsolete_schedule]
      end
    end
  end
end
