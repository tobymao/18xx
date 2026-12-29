# frozen_string_literal: true

require 'spec_helper'
require_relative '../../../../lib/engine/game/g_18_africa/spec_helpers'
require 'view/game/companies_table'
require 'view/game/ipo_rows'

describe View::Game::IpoRows do
  include G18AfricaSpecHelpers

  let(:game) { Engine::Game::G18Africa::Game.new(%w[a b c], id: 1) }
  let(:nodes) { [] }

  def render_with(selected_company)
    component = described_class.new(nil, game: game, selected_company: selected_company)
    allow(component).to receive(:h) do |tag, props = {}, children = nil|
      node = [tag, props, children]
      nodes << node
      node
    end
    component.render
  end

  describe '18Africa Bank Discard' do
    before do
      reach_first_stock_round
      advance while game.turn == 1
      advance
    end

    it 'names the Bank Discard in the title and on the buy button' do
      card = game.bank_discard.last
      expect(step.can_buy_company?(current, card)).to be(true)

      render_with(card)

      title = nodes.find { |node| node[0] == 'div.player.title.nowrap' }
      button = nodes.find { |node| node[0] == :button }
      expect(title[2]).to eq(["Bank Discard (Bank Deck: #{game.bank_deck.size} cards)"])
      expect(button[2]).to eq("Buy #{card.name} from Bank Discard for #{game.format_currency(card.value)}")
    end

    it 'shows the face-up Bank Deck in its own row' do
      game.bank_deck.replace(game.bank_deck.first(2))
      game.bank_discard.replace(game.bank_discard.last(1))
      card = game.bank_deck.first
      expect(step.can_buy_company?(current, card)).to be(true)

      render_with(card)

      titles = nodes.select { |node| node[0] == 'div.player.title.nowrap' }.map { |node| node[2] }
      buttons = nodes.select { |node| node[0] == :button }.map { |node| node[2] }
      expect(titles).to eq([['Bank Discard (Bank Deck: 2 cards)'], ['Bank Deck (face up)']])
      expect(buttons).to include("Buy #{card.name} from Bank Deck for #{game.format_currency(card.value)}")
    end
  end
end
