# frozen_string_literal: true

require 'spec_helper'
require 'view/game/help'

describe View::Game::Help do
  let(:nodes) { [] }

  def render_help(help)
    game = double(round: double(active_step: double(help: help)))
    component = described_class.new(nil, game: game)
    allow(component).to receive(:h) do |tag, props = {}, children = nil|
      if children.nil? && !props.is_a?(Hash)
        children = props
        props = {}
      end
      nodes << [tag, props, children]
      [tag, props, children]
    end
    component.render
  end

  def texts(tag)
    nodes.select { |t, _, _| t == tag }.map(&:last)
  end

  it 'renders each line of text' do
    render_help(['First line', 'Second line'])

    expect(texts('div')).to include('First line', 'Second line')
  end

  it 'renders a table with its highlighted cells' do
    render_help([{ header: %w[Name A B], rows: [['Row', 'a', { text: 'b', highlight: true }]] }, 'After'])

    expect(texts(:th)).to eq(%w[Name A B])
    expect(texts(:td)).to eq(%w[Row a b])
    highlighted = nodes.find { |t, _, c| t == :td && c == 'b' }
    expect(highlighted[1][:style]).to include(fontWeight: 'bold')
    expect(texts('div')).to include('After')
  end

  it 'renders a table returned on its own' do
    render_help({ header: %w[Name], rows: [%w[Row]] })

    expect(texts(:td)).to eq(%w[Row])
  end
end
