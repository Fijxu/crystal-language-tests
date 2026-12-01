require "http/server"
require "http/client"
require "openssl"
require "benchmark"

ready = Channel(Nil).new

# The server runs in one CPU core and the client in another
# to get fair results ^^.
# It may not look like they run in different CPUs but just
# take a look at `thread-test.cr`, compile it, open `htop` and run it.
# You will see that the process is using 100% of CPU in two cores.
server_fiber = Fiber::ExecutionContext::Concurrent.new("server")
client_fiber = Fiber::ExecutionContext::Concurrent.new("client")

server_fiber.spawn do
  tls = OpenSSL::SSL::Context::Server.new
  tls.certificate_chain = "cert.pem"
  tls.private_key = "key.pem"

  server = HTTP::Server.new do |context|
    context.response.content_type = "text/plain"
    context.response.print "XD"
  end

  address = server.bind_tls "0.0.0.0", 8443, tls
  puts "Listening on https://#{address}"
  ready.send nil
  server.listen
end

client_fiber.spawn do
  ready.receive

  client_tls = OpenSSL::SSL::Context::Client.new
  client_tls.ca_certificates = "cert.pem"

  Benchmark.ips do |x|
    x.report("Shared TLS Context") do
      response = HTTP::Client.get("https://localhost:8443/", tls: client_tls)
    end
    x.report("Non shared TLS Context") do
      # This is like if HTTP::Client.new() were spawning a new context each time
      # as that is how HTTP::Client works when `tls: nil`, but here we handle it manually
      # to pass the selfsigned certificate.
      client_tls = OpenSSL::SSL::Context::Client.new
      client_tls.ca_certificates = "cert.pem"
      response = HTTP::Client.get("https://localhost:8443/", tls: client_tls)
    end
  end
end

sleep
