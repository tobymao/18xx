# frozen_string_literal: true

require 'spec_helper'
require_relative '../../../../lib/engine/game/g_18_oe/helpers'
require 'view/game/round/stock'
require 'view/game/choose'
require 'view/game/train_schedule'

describe View::Game::Round::Stock do
  include G18OESpecHelpers

  let(:game) { new_game({ 1 => 'a', 2 => 'b', 3 => 'c' }) }
  let(:round) { stock_round!(game) }
  let(:player_a) { game.players[0] }
  let(:player_b) { game.players[1] }
  let(:lnwr) { start_major!(game, 'LNWR', player_a) }
  let(:minor_b) { start_minor!(game, 'B', player_b, 'SP') }
  let(:minor_d) { start_minor!(game, 'D', player_a, 'RU') }
  let(:nodes) { [] }
  let(:selected) { minor_b }
  let(:component) { described_class.new(nil, game: game, selected_corporation: selected, last_player: player_a) }

  before do
    game.singleton_class.send(:public, :corporation_available?, :show_ipo_rows?, :hand_companies_for_stock_round)
    round
    allow(game).to receive(:major_phase?).and_return(true)
    game.phase.next!
    lnwr
    minor_b
    minor_d
    act!(round, Engine::Action::Choose.new(player_a, choice: lnwr.id))
    allow(component).to receive(:h) do |tag, props = {}, children = nil|
      node = [tag, props, children]
      nodes << node
      node
    end
    allow(component).to receive(:process_action) { |action| round.process_action(action) }
  end

  def merge_button
    nodes.find { |node| node[0] == :button && node.last == 'Merge' }
  end

  def panel
    nodes.find { |node| node[0] == :div && node[1].is_a?(Hash) && node[1].dig(:style, :flexDirection) == 'column' }
  end

  def status_text
    panel[2][0][2]
  end

  def side_payment
    panel[2].find { |node| node[0] == View::Game::MergeSidePayment }
  end

  def card_targets
    nodes.select { |node| node[0] == View::Game::Corporation }.map { |node| node[1][:corporation] }
  end

  describe 'the merge panel' do
    context 'when nothing is selected' do
      let(:selected) { nil }

      it 'prompts for a minor' do
        component.render

        expect(status_text).to eq('Select what to merge into LNWR')
        expect(side_payment[1][:target]).to be_nil
      end
    end

    context 'when the player\'s own minor is selected' do
      let(:selected) { minor_d }

      it 'names the minor and the major' do
        component.render

        expect(status_text).to eq('Merge D into LNWR')
        expect(side_payment[1][:target]).to eq(minor_d)
      end
    end

    it 'names the other player\'s minor with its owner' do
      component.render

      expect(status_text).to eq('Merge B (b) into LNWR')
      expect(side_payment[1]).to include(step: round.active_step, corporation: lnwr, target: minor_b)
    end

    context 'when the merging major itself is selected' do
      let(:selected) { lnwr }

      it 'prompts for a minor' do
        component.render

        expect(status_text).to eq('Select what to merge into LNWR')
        expect(side_payment[1][:target]).to be_nil
      end
    end

    context 'when the step offers no side payment' do
      it 'shows only the status row' do
        allow(round.active_step).to receive(:merge_side_payment?).and_return(false)
        component.render

        expect(panel[2].size).to eq(1)
      end
    end

    it 'renders the same card nodes whatever is selected' do
      render_with = lambda do |corporation|
        nodes.clear
        view = described_class.new(nil, game: game, selected_corporation: corporation, last_player: player_a)
        allow(view).to receive(:h) do |tag, props = {}, children = nil|
          node = [tag, props, children]
          nodes << node
          node
        end
        view.render
        card_targets
      end

      none = render_with.call(nil)

      expect(render_with.call(minor_b)).to eq(none)
      expect(render_with.call(minor_d)).to eq(none)
    end
  end

  describe 'a blocking stock-round step without ipo_type' do
    it 'renders the un-IPOed corporation cards without raising' do
      round.merge_target = nil
      round.merge_initiator = nil
      give_company!(player_a, game.company_by_id('BBBT'))
      step = round_step(round, Engine::Game::G18OE::Step::BBBTAbility)
      step.start!(player_a, :custody)
      allow(round).to receive(:active_step).and_return(step)

      expect { component.render }.not_to raise_error
    end
  end

  describe 'the consent prompt' do
    it 'restates the deal with the agreed terms' do
      component.store[:merge_terms] = [minor_b, { price: 75, payer: player_b }]
      allow(component).to receive(:check_consent)
      component.render

      merge_button[1][:on][:click].call

      deal = "merging B into LNWR, with b paying a #{game.format_currency(75)}"
      expect(component).to have_received(:check_consent).with(player_a, player_b, anything, deal: deal)
    end

    it 'restates the plain deal without terms' do
      allow(component).to receive(:check_consent)
      component.render

      merge_button[1][:on][:click].call

      expect(component).to have_received(:check_consent).with(player_a, player_b, anything, deal: 'merging B into LNWR')
    end
  end

  describe 'merging another player\'s minor' do
    it 'merges after consent with the agreed terms' do
      component.store[:merge_terms] = [minor_b, { price: 75, payer: player_b }]
      allow(component).to receive(:check_consent) { |_entity, _consenters, click| click.call }
      a_cash = player_a.cash
      b_cash = player_b.cash
      component.render

      merge_button[1][:on][:click].call

      expect(round.merged_majors).to include(lnwr)
      expect(player_b.cash).to eq(b_cash - 75)
      expect(player_a.cash).to eq(a_cash + 75)
    end

    it 'ignores terms agreed for a different minor' do
      component.store[:merge_terms] = [minor_d, { price: 75, payer: player_b }]
      allow(component).to receive(:check_consent) { |_entity, _consenters, click| click.call }
      component.render

      merge_button[1][:on][:click].call

      action = round.players_history[player_a][minor_b].first
      expect(action.price).to be_nil
      expect(action.payer).to be_nil
    end

    context 'when the minor\'s owner initiates' do
      let(:component) { described_class.new(nil, game: game, selected_corporation: selected, last_player: player_b) }

      it 'names the major\'s president for consent' do
        act!(round, Engine::Action::Pass.new(player_a))
        pass_until!(round, player_b)
        act!(round, Engine::Action::Choose.new(player_b, choice: lnwr.id))
        allow(component).to receive(:check_consent)
        component.render

        merge_button[1][:on][:click].call

        expect(component).to have_received(:check_consent).with(player_b, player_a, anything, deal: anything)
      end
    end

    context 'when a non-mergeable other-player corporation is selected' do
      let(:other_major) { start_major!(game, 'GWR', player_b) }
      let(:selected) { other_major }

      it 'asks its owner for consent' do
        allow(component).to receive(:check_consent)
        component.render

        merge_button[1][:on][:click].call

        expect(component).to have_received(:check_consent).with(player_a, player_b, anything, deal: anything)
      end
    end
  end

  describe 'merging the player\'s own minor' do
    let(:selected) { minor_d }

    it 'merges without asking for consent' do
      expect(component).not_to receive(:check_consent)
      component.render

      merge_button[1][:on][:click].call

      expect(round.merged_majors).to include(lnwr)
    end
  end
end
