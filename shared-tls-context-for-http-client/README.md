# The importance of using a shared TLS context for HTTP::Client in Crystal

Crystal creates a new TLS context each time a new `HTTP::Client` is created,
consuming a lot of CPU just to create a new TLS context again and again on new
clients

This is what Crystal does when you create a new `HTTP::Client` (which also includes
standalone `HTTP::Client.get()` method calls and so on,
as they also create a new `HTTP::Client`):

```crystal
  def initialize(@host : String, port = nil, tls : TLSContext = nil)
    check_host_only(@host)

    {% if flag?(:without_openssl) %}
      if tls
        raise "HTTP::Client TLS is disabled because `-D without_openssl` was passed at compile time"
      end
      @tls = nil
    {% else %}
      @tls = case tls
             when true # <-- here! It's creating a new Context on each
                       # new client that is created for HTTPS requests.
               OpenSSL::SSL::Context::Client.new
             when OpenSSL::SSL::Context::Client
               tls
             when false, nil
               nil
             end
    {% end %}

    @port = (port || (@tls ? 443 : 80)).to_i
  end
```

Reference: <https://github.com/crystal-lang/crystal/blob/1447d239f/src/http/client.cr#L138-L145>

## Benchmark

Numbers speak by themselves, I'm not going to explain this shit.

```bash
user@pc ~/D/g/c/shared-tls-context-for-http-client (master)> ./main
    Shared TLS Context 523.65  (  1.91ms) (± 2.93%)  262kB/op        fastest
Non shared TLS Context  77.14  ( 12.96ms) (± 8.47%)  262kB/op   6.79× slower
```

```bash
user@pc ~/D/g/c/shared-tls-context-for-http-client (master)> ./external-domain
    Shared TLS Context 209.01  (  4.78ms) (± 6.98%)  133kB/op        fastest
Non shared TLS Context  60.30  ( 16.58ms) (± 7.07%)  133kB/op   3.47× slower
```

## Solution

Just use a shared TLS context xd:

```crystal
tls = OpenSSL::SSL::Context::Client.new
client = HTTP::Client.new(host: "example.com", tls: client_tls)
```

Or if you have a lot of `HTTP::Client` all over your codebase,
you can use a constant that can be accessed from anywhere, is
thread safe so not need to worry about races.

```crystal
GLOBAL_TLS_CONTEXT = OpenSSL::SSL::Context::Client.new

client = HTTP::Client.new(host: "example.com", tls: GLOBAL_TLS_CONTEXT)

module XDLOL
  extend self

  def some_func_xd()
    client = HTTP::Client.new(host: "exampleXDLOL.com", tls: GLOBAL_TLS_CONTEXT)
  end
end
```

Or just do this so you don't repeat the change it all across the
codebase xd:

```crystal
GLOBAL_TLS_CONTEXT = OpenSSL::SSL::Context::Client.new

class HTTP::Client
  # This will only work for `.new()` calls tho.
  def new(@host : String, port = nil, tls : TLSContext = GLOBAL_TLS_CONTEXT)
    previous_def(@host, port, tls)
  end
end

client = HTTP::Client.new(host: "example.com", tls: GLOBAL_TLS_CONTEXT)
```

Or just do this anywhere in your code and that will make any HTTP::Client
with any method to the a shared TLS context.

```crystal
GLOBAL_TLS_CONTEXT = OpenSSL::SSL::Context::Client.new

class HTTP::Client
  def self.exec(method : String, url : String | URI, headers : HTTP::Headers? = nil, body : BodyType = nil, tls : TLSContext = nil) : Response
    tls ||= GLOBAL_TLS_CONTEXT if url.to_s.starts_with?("https://")
    previous_def(method, url, headers, body, tls)
  end
end
```

---

Enjoy, don't waste CPU time on useless new TLS contexts.
