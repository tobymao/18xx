# frozen_string_literal: true

require_relative '../../company'
require_relative '../../share_holder'

module Engine
  module Game
    module G1892CT
      class Company < Engine::Company
        include Engine::ShareHolder
      end
    end
  end
end
