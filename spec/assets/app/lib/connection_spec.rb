# frozen_string_literal: true

require 'spec_helper'
require 'lib/connection'

describe Lib::Connection do
  let(:sent) { [] }
  let(:connection) do
    requests = sent
    Class.new(described_class) do
      define_method(:start_message_bus) { nil }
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
end
