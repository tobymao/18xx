# frozen_string_literal: true

require 'spec_helper'
require 'lib/connection'

describe Lib::Connection do
  let(:sent) { [] }
  let(:connection) do
    requests = sent
    Class.new(described_class) do
      define_method(:start_message_bus) { nil }
      define_method(:warn_before_leaving) { nil }
      define_method(:post) { |_path, data, &block| requests << [data, block] }
    end.new(nil)
  end

  it 'sends each move after the previous one is saved, and none after a refusal' do
    %w[first second third].each { |move| connection.post_in_order('/action', move) { |_response| nil } }
    expect(sent.map(&:first)).to eq(%w[first])

    sent.last.last.call('action' => {})
    expect(sent.map(&:first)).to eq(%w[first second])

    sent.last.last.call('error' => 'Game out of sync')
    expect(sent.map(&:first)).to eq(%w[first second])
  end

  it 'has unsent moves only while a move waits for the previous one to be saved' do
    connection.post_in_order('/action', 'first') { |_response| nil }
    expect(connection).not_to be_unsent_moves

    connection.post_in_order('/action', 'second') { |_response| nil }
    expect(connection).to be_unsent_moves

    sent.last.last.call('action' => {})
    expect(connection).not_to be_unsent_moves
  end

  it 'has no unsent moves after a refusal' do
    2.times { connection.post_in_order('/action', 'move') { |_response| nil } }
    sent.last.last.call('error' => 'Game out of sync')

    expect(connection).not_to be_unsent_moves
  end
end
