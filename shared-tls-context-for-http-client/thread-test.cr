require "http/server"
require "http/client"
require "openssl"
require "benchmark"

server_fiber = Fiber::ExecutionContext::Concurrent.new("server")
client_fiber = Fiber::ExecutionContext::Concurrent.new("client")

server_fiber.spawn do
  Benchmark.ips do |x|
    x.report("ekisde") do
      test = 1 * 2
      test = test * 5
    end
  end
end

client_fiber.spawn do
  Benchmark.ips do |x|
    x.report("sdd23dx") do
      test = 1 * 2
      test = test * 5
    end
  end
end

sleep
