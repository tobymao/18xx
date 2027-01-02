# frozen_string_literal: true

require_relative '../../lib/chat_mentions'

describe ChatMentions do
  let(:users) { ['Jo', 'John', 'John Smith', 'allen', 'J.R. (x)', 'Ann '].map { |name| double(name: name) } }

  {
    'hello John' => [],
    '@Jo' => ['Jo'],
    '@John' => ['John'],
    '@John Smith' => ['John Smith'],
    '@John, your turn' => ['John'],
    "@John's turn" => ['John'],
    '@Jo and @John' => %w[Jo John],
    '@jOHN' => ['John'],
    '@allen' => ['allen'],
    '@J.R. (x)' => ['J.R. (x)'],
    '@JxR. (x)' => [],
    '@John Smithers' => ['John'],
    '@Johnny' => [],
    '@John_2' => [],
    '@Johné' => [],
    '@Allison' => [],
    '@Ann' => ['Ann '],
    '@Ann hi' => ['Ann '],
    '@Ann, hi' => ['Ann '],
    '@Anna hi' => [],
  }.each do |message, mentioned|
    it "finds #{mentioned.empty? ? 'nobody' : mentioned.join(' and ')} in '#{message}'" do
      expect(described_class.mentioned_users(message, users).map(&:name)).to eq(mentioned)
    end
  end

  ['@all', 'hello @All!', '@allen and @all'].each do |message|
    it "finds everyone in '#{message}'" do
      expect(described_class.mentioned_users(message, users)).to eq(users)
    end
  end
end
