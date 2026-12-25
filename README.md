# mruby-vedis   [![Build Status](https://travis-ci.org/matsumoto-r/mruby-vedis.png?branch=master)](https://travis-ci.org/matsumoto-r/mruby-vedis)
Binding vedis for mruby.

Vedis is a embeddable datastore and self-contained C library that supports over 70 commands similar to Redis.

The major difference from Redis is no networking layer since Vedis runs in the same process of the host application.

Please see the official [Vedis homepage](http://vedis.symisc.net/index.html) for more detail.

## Install by mrbgems

Add the following line to `build_config.rb`:

```ruby
MRuby::Build.new do |conf|

    # ... (snip) ...

    conf.gem :github => 'matsumoto-r/mruby-vedis'
end
```

### vedis

`src/vedis.c` and `src/vedis.h` come from
[symisc/vedis](https://github.com/symisc/vedis) at commit
`005e6be398fc905123ac61b45a4fbabff5fbff71` (version 1.2.6), with changes of this
gem: `git log -- src/vedis.c` shows them. The build does not clone vedis.

## Usage

```ruby
# In-Memory
v = Vedis.new

# On-Disk
# v = Vedis.new "/path/to/vedis.db"

# sym ok
v["test"] = "bbb"
v[:hoge] = 2
v[:foo] = 3
v.set :fuga, "aaa"

# exec
r1 = v.exec "MSET username james age 27 mail dude@example.com"
r2 = v.exec "MGET username age mail"

p v["test"]     #=> "bbb"
p v[:hoge]      #=> "2"
p v["foo"]      #=> "3"
p v.get :fuga   #=> "aaa"
p r1            #=> nil
p r2            #=> ["james", "27", "dude@example.com"]
```

### Keys and values

A key is a String or a Symbol; another object raises `RuntimeError`. A key and
a value can have any byte: `v["a b"]`, `v["a;b"]` and `v["'a'"]` are keys of
their own. `v[key]` and `v.get(key)` return `""` for a key that the store does
not have, `v.exists?(key)` tells the two apart, and `v.del(key)` raises
`RuntimeError` for it. The empty key raises `RuntimeError` in `v[key] = value`,
`v.set`, `v.append` and `v.del`.

`v.exec` runs a String with commands of vedis: `;` ends a command, and quotes
hold a key or a value with blanks together. It returns the result of the last
command, and `nil` when there is none. A command reads a key that is a number as
one, so that `v.exec "SET 007 a"` stores the value of `v["7"]`. Use the methods
above, not `v.exec`, for a key or a value that comes from outside of the program.

### The file of a store

`Vedis.new "/path/to/vedis.db"` keeps the store in this file, with pages of 4096
bytes. A page whose records do not fit into it is not read, and a file with
pages of another size is not opened. Put the file into a directory that only the
user of the program can write to all the same.

A table (`HSET`, `SADD`, `LPUSH`) of such a store is in records whose keys start
with a null byte and `vt`. The methods above do not reach these records: a key
that starts in this way raises `RuntimeError` in `v[key] = value`, `v.set`,
`v.append` and `v.del`, and the store has none in `v[key]`, `v.exists?` and
`v.strlen`. In files of earlier versions, the records of two tables could have
the same key. The first write to such a file, and the first use of a table in
it, reads the whole file once and gives the records new keys, which earlier
versions do not find.

## Benchmark comparing Vedis with Redis

### Simple benchmark

```ruby
class SimpleBenchmark

  def initialize(width = 0)
    @width = width
  end

  def measure(label)
    start = Time.now
    yield if block_given?
    passed = Time.now - start

    puts "#{make_fixed_label(label)}passed time #{passed} sec"
  end

  def make_fixed_label(label)
   if @width - label.length > 0
      label + ' ' * (@width - label.length)
    else
      label
    end
  end

end

benchmark = SimpleBenchmark.new
r = Redis.new "127.0.0.1", 6379
v = Vedis.new
n = 100000

[r, v].each do |kvs|
  benchmark.measure("#{kvs.class}: ") do
    n.times do |t|
      kvs.set t.to_s, t.to_s
    end
  end
end

r.close
v.close
```

### Results

```bash
$ mruby test_vedis_redis.rb
Redis: passed time 10.785598 sec
Vedis: passed time 0.06595 sec
```

## License

mruby-vedis is licensed under the Sleepycat License, see the LICENSE file.
