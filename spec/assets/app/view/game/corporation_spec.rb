# frozen_string_literal: true

require 'spec_helper'
require 'view/game/corporation'

describe View::Game::Corporation do
  let(:game) { Engine::Game::G1846::Game.new(%w[Alice Bob Carol], seed: 6) }
  let(:corporation) { game.corporations.first }
  let(:company) { game.companies.find { |c| c.id == 'SC' } }
  let(:component) { described_class.new(nil, corporation: corporation, game: game) }

  def strings(node, found = [])
    case node
    when String
      found << node
    when Array
      node.each { |part| strings(part, found) }
    end
    found
  end

  before do
    corporation.assign!(company.id)
    game.hex_by_id('I1').assign!(company.id)

    allow(component).to receive(:h) { |tag, props = {}, children = nil| [tag, props, children] }
  end

  it 'shows the assigned hex rather than the private abbreviation' do
    rendered = strings(component.render_tokens)

    expect(rendered).to include('I1')
    expect(rendered).not_to include('SC')
  end

  describe '#render_abilities' do
    def tags_for(node, text)
      return [] unless node.is_a?(Array)
      return [node[0]] if node[2] == text

      node.flat_map { |part| tags_for(part, text) }
    end

    it 'lets a long description wrap instead of cutting it off' do
      description = 'Commodities: GOLD COTTON JEWELRY TEA SPICES ORE'
      ability = Engine::Ability::Description.new(type: 'description', description: description)

      expect(tags_for(component.render_abilities([ability]), description)).to eq([:div])
    end
  end

  describe '#render_revenue_history' do
    def record_run(routes, kind, revenue)
      action = Engine::Action::Dividend.new(corporation, kind: kind)
      corporation.operating_history[[2, 1]] = Engine::OperatingInfo.new(routes, action, revenue, [])
      component.render_revenue_history
    end

    def last_run(node)
      case node
      when Array
        return [node[2], node[1][:attrs][:title]] if node[0] == 'span.bold'

        node.each do |part|
          found = last_run(part)
          return found if found
        end
      end
      nil
    end

    it 'reports a run paid without routes, as a national does (§11.3.10)' do
      expect(last_run(record_run([], 'payout', 120))).to eq(['$120', 'paid out'])
    end

    it 'reports a withheld run without routes, as in the abbreviated final OR (§13)' do
      expect(last_run(record_run([], 'withhold', 120))).to eq(['[$120]', 'withheld'])
    end

    it "still reports that a railroad didn't run when it recorded no routes and no revenue" do
      expect(last_run(record_run([], 'withhold', 0))).to eq(['[$0]', 'did not run'])
    end

    it 'reports the dividend kind of a route run that paid nothing' do
      train = game.trains.first
      run = Struct.new(:train, :connection_hexes, :halts, :node_signatures).new(train, [], 0, [])

      expect(last_run(record_run([run], 'withhold', 0))).to eq(['[$0]', 'withheld'])
    end
  end
end
