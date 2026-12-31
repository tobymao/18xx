# frozen_string_literal: true

require 'spec_helper'
require './spec/support/price_protection_auto_buy'

describe Engine::Game::G1850::Game do
  describe '115810' do
    include_examples 'auto buy during price protection',
                     fixture: '1850/115810', action: 89, president: 'Player 2', corporation: 'KATY'
  end
end
