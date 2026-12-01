require "http/client"
require "openssl"
require "benchmark"

client_tls = OpenSSL::SSL::Context::Client.new
domain = "sf.nadeko.net"

class HTTP::Client
  def initialize(@host : String, port = nil, tls : TLSContext = GLOBAL_TLS_CONTEXT)
    previous_def(@host, port, tls)
  end
end

Benchmark.ips do |x|
  x.report("Shared TLS Context") do
    response = HTTP::Client.get("https://" + domain, tls: client_tls)
  end
  x.report("Non shared TLS Context") do
    response = HTTP::Client.get("https://" + domain)
  end
end
