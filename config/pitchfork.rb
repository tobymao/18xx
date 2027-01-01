# frozen_string_literal: true

PRODUCTION = ENV['RACK_ENV'] == 'production'

# each worker picks its own limits from these ranges so that they don't all restart together
MAX_REQUESTS = (12_288..16_448)
MAX_MEMORY_KB = ((384 * 1024)..(512 * 1024))
REQUESTS_PER_MEMORY_CHECK = 16

listen 9292
worker_processes PRODUCTION ? 4 : 1
timeout PRODUCTION ? 15 : 60
setpgid PRODUCTION # let debug! read from the terminal in development

max_requests = nil
max_memory_kb = nil

before_fork do |_server|
  DB.disconnect
end

after_worker_fork do |_server, _worker|
  MessageBus.after_fork
  max_requests = rand(MAX_REQUESTS)
  max_memory_kb = rand(MAX_MEMORY_KB)
end

if PRODUCTION
  after_request_complete do |server, worker, _env|
    requests = worker.requests_count

    if requests >= max_requests
      server.logger.warn("#{worker.to_log} restarting after #{requests} requests")
      exit
    end

    if (requests % REQUESTS_PER_MEMORY_CHECK).zero?
      memory_kb = Pitchfork::MemInfo.new(Process.pid).rss

      if memory_kb > max_memory_kb
        server.logger.warn("#{worker.to_log} restarting at #{memory_kb} kB, over its limit of #{max_memory_kb} kB")
        exit
      end
    end
  end
end
