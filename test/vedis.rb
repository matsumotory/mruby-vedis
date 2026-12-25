##
## Vedis Test
##

assert("Vedis#set, Vedis#get") do
  v = Vedis.new
  v.set "hoge", "fuga"
  assert_equal "fuga", v.get("hoge")
end

assert("Vedis#set, Vedis#get by fixnum value") do
  v = Vedis.new
  v.set "hoge", 1
  assert_equal "1", v.get("hoge")
end

assert("Vedis#set, Vedis#get by sym") do
  v = Vedis.new
  v.set :hoge, "fuga"
  assert_equal "fuga", v.get(:hoge)
end

assert("Vedis#[]=, Vedis#[]") do
  v = Vedis.new
  v["hoge"] = "fuga"
  assert_equal "fuga", v["hoge"]
end

assert("Vedis#[]=, Vedis#[] by fixnum value") do
  v = Vedis.new
  v["hoge"] = 1
  assert_equal "1", v["hoge"]
end

assert("Vedis#[]=, Vedis#[] by sym") do
  v = Vedis.new
  v[:hoge] = "fuga"
  assert_equal "fuga", v[:hoge]
end

assert("Vedis#[] by On-Disk Data Store") do
  v = Vedis.new "/tmp/mruby-vedis-test.db"
  v[:hoge] = "fuga"
  assert_equal "fuga", v[:hoge]
end

assert("Vedis#exec") do
  v = Vedis.new
  r1 = v.exec "MSET username james age 27 mail dude@example.com"
  r2 = v.exec "MGET username age mail"
  assert_equal nil, r1 
  assert_equal ["james", "27", "dude@example.com"] , r2 
end

assert("Vedis#append") do
  v = Vedis.new
  v["hoge"] = "aaa"
  assert_equal(true, v.append("hoge", " bbb"))
  assert_equal("aaa bbb", v["hoge"])
  assert_equal(true, v.append("fuga", "ccc"))
  assert_equal("ccc", v["fuga"])
end

assert("Vedis#append, by sym") do
  v = Vedis.new
  v[:hoge] = "aaa"
  assert_equal(true, v.append(:hoge, " bbb"))
  assert_equal("aaa bbb", v[:hoge])
  assert_equal(true, v.append(:fuga, "ccc"))
  assert_equal("ccc", v[:fuga])
end

assert("Vedis#<<") do
  v = Vedis.new
  v["hoge"] = "aaa"
  assert_equal(true, v << {:fuga => "ccc", :hoge => " bbb"})
  assert_equal("aaa bbb", v["hoge"])
  assert_equal("ccc", v["fuga"])
end

assert("Vedis#exist?") do
  v = Vedis.new
  v["hoge"] = "aaa"
  assert_true(v.exists?("hoge"))
  assert_false(v.exists?("fuga"))
end

assert("Vedis#exist?, by sym") do
  v = Vedis.new
  v[:hoge] = "aaa"
  assert_true(v.exists?(:hoge))
  assert_false(v.exists?(:fuga))
end

assert("Vedis#strlen") do
  v = Vedis.new
  v["hoge"] = "aaa"
  assert_equal(3, v.strlen("hoge"))
  assert_equal(0, v.strlen("fuga"))
end

assert("Vedis#strlen, by sym") do
  v = Vedis.new
  v[:hoge] = "aaa"
  assert_equal(3, v.strlen(:hoge))
  assert_equal(0, v.strlen(:fuga))
end

assert("Vedis#close") do
  v = Vedis.new
  v.close
  v.close # ignore second close
end

# The message of the exception that the block raises
def vedis_error
  yield
  nil
rescue RuntimeError => e
  e.message
end

assert("Vedis, the stores after an error") do
  v = Vedis.new
  other = Vedis.new
  v["hoge"] = "fuga"
  other["hoge"] = "piyo"

  3.times do
    # the message is that of this error alone
    assert_equal "vedis error: Empty key\n", vedis_error { v[""] = "a" }
    assert_equal "vedis error: Empty key\n", vedis_error { v.append("", "a") }
    assert_equal "vedis error: Empty key\n", vedis_error { v.del("") }
    # a key that the store does not have
    assert_equal "vedis unexpected error", vedis_error { v.del("nokey") }

    assert_equal "fuga", v["hoge"]
    assert_equal "piyo", other["hoge"]
    v["count"] = "1"
    assert_equal "1", v["count"]
    assert_equal "count", v.del("count")
  end

  v.close
  assert_equal "piyo", other["hoge"]
  other.close
end

assert("Vedis, the stores after an error of the database file") do
  other = Vedis.new
  other["hoge"] = "piyo"
  v = Vedis.new "/nonexistent/mruby-vedis-test/test.db"

  messages = (1..3).map { vedis_error { v["hoge"] = "fuga" } }
  assert_equal 0, messages[0].index("vedis error: ")
  assert_true messages[0].size > "vedis error: \n".size
  # one error, not all errors since the store was opened
  assert_equal messages[0], messages[1]
  assert_equal messages[0], messages[2]

  assert_equal "piyo", other["hoge"]
  begin
    v.close
  rescue RuntimeError
  end
  assert_equal "piyo", other["hoge"]
  other.close
end

assert("Vedis, a store that is closed") do
  v = Vedis.new
  v["hoge"] = "fuga"
  v.close

  assert_raise(RuntimeError) { v["hoge"] }
  assert_raise(RuntimeError) { v["hoge"] = "fuga" }
  assert_raise(RuntimeError) { v.exists?("hoge") }
  assert_raise(RuntimeError) { v.strlen("hoge") }
  assert_raise(RuntimeError) { v.append("hoge", "fuga") }
  assert_raise(RuntimeError) { v.del("hoge") }
  assert_raise(RuntimeError) { v.commit }
  assert_nil v.exec("GET hoge")
end

# Each object that is no key. A script can have them from a header that a
# request does not have or has twice, or from JSON.
NOT_KEYS = [nil, true, false, 1, 12345, 1.5, [], ["hoge"], ["a", "b", "c", "d"], {"hoge" => "fuga"}]

assert("Vedis, a key that is not a String or a Symbol") do
  v = Vedis.new
  v["hoge"] = "fuga"

  NOT_KEYS.each do |key|
    [
      -> { v[key] },
      -> { v[key] = "a" },
      -> { v.get(key) },
      -> { v.set(key, "a") },
      -> { v.append(key, "a") },
      -> { v.exists?(key) },
      -> { v.strlen(key) },
      -> { v.del(key) }
    ].each { |call| assert_equal "vedis key type is string or symbol", vedis_error(&call) }
  end

  assert_equal "fuga", v["hoge"]
  assert_equal :hoge, v.del(:hoge)
  assert_false v.exists?("hoge")
  v.close
end

assert("Vedis.new, a file name that is not a String") do
  [nil, 1, 1.5, :"test.db", ["test.db"]].each do |file|
    assert_raise(TypeError) { Vedis.new file }
  end
  assert_raise(ArgumentError) { Vedis.new "test.db\0" }
end

# The key of each method is the whole String, whatever is in it
VEDIS_KEYS = ["a", "a b", " a", "a ", "a;b", "; SET admin yes", "a; SET admin yes", "a; DEL admin", "a; ABORT",
              "a; NOSUCH", "'a'", "\"a\"", "'a", "a\nb", "a\0b", "\0", "007", "1.0", "-1", "\xff\xfe", "k" * 1000]

assert("Vedis, the characters of a key") do
  v = Vedis.new
  v["admin"] = "no"

  VEDIS_KEYS.each do |key|
    assert_equal "", v[key]
    assert_equal "", v.get(key)
    assert_false v.exists?(key)
    assert_equal 0, v.strlen(key)
  end

  VEDIS_KEYS.each_with_index { |key, i| v[key] = "value #{i}" }
  VEDIS_KEYS.each_with_index do |key, i|
    assert_equal "value #{i}", v[key]
    assert_equal "value #{i}", v.get(key)
    assert_true v.exists?(key)
    assert_equal "value #{i}".size, v.strlen(key)
  end

  VEDIS_KEYS.each_with_index { |key, i| v.append(key, "+") }
  VEDIS_KEYS.each_with_index do |key, i|
    assert_equal "value #{i}+", v[key]
    assert_equal key, v.del(key)
    assert_equal "", v[key]
    assert_false v.exists?(key)
  end

  # no other key was read or written
  assert_equal "no", v["admin"]
  v.close
end

assert("Vedis, the empty key") do
  v = Vedis.new
  assert_equal "", v[""]
  assert_false v.exists?("")
  assert_equal 0, v.strlen("")
  v.close
end

assert("Vedis, the bytes of a value") do
  v = Vedis.new
  ["", "a", "a b;c", "a\0b", "\0", "\xff\xfe", "v" * 100000].each do |value|
    v["hoge"] = value
    assert_equal value, v["hoge"]
    assert_equal value, v.get(:hoge)
    assert_equal value.bytesize, v.strlen("hoge")
    assert_true v.exists?("hoge")
  end
  v.close
end

assert("Vedis, keys and values that are Symbols") do
  v = Vedis.new
  v[:abc] = :xyz
  v[:"a-b c"] = :a_longer_symbol
  assert_equal "xyz", v[:abc]
  assert_equal "xyz", v["abc"]
  assert_equal "a_longer_symbol", v[:"a-b c"]
  assert_equal "a_longer_symbol", v["a-b c"]
  assert_equal "", v[:xyz]
  assert_equal true, v.append(:abc, :def)
  assert_equal "xyzdef", v[:abc]
  v.close
end

assert("Vedis#exec without a command") do
  v = Vedis.new
  v.exec "SET session alice"
  ["", " ", "\n", ";", " ;; ; "].each do |cmd|
    assert_equal "alice", v.exec("GET session")
    # not the result of the command before
    assert_nil v.exec(cmd)
  end
  assert_equal "alice", v.exec("; GET session ;")
  assert_nil v.exec("GET nokey")
  assert_nil v.exec("nocommand")
  v.close
end

assert("Vedis, the log of the errors has those of one call") do
  v = Vedis.new
  v["hoge"] = "fuga"
  30.times do |i|
    assert_nil v.exec("nocommand#{"x" * 10000}#{i}")
    assert_true VedisHelper.log_size(v) < 11000
    assert_equal "", v[""]
    assert_equal "fuga", v["hoge"]
    assert_equal 0, VedisHelper.log_size(v)
    v.exec "SET"
    assert_equal "fuga", v.exec("GET hoge")
    assert_equal 0, VedisHelper.log_size(v)
  end
  v.close
end

assert("Vedis#exec, any number of tables") do
  v = Vedis.new
  users = (0...60).to_a
  users.each { |i| v.exec "HSET session:#{i} user u#{i}" }
  # vedis arranges its tables anew at 128, 256 and 512 of them
  600.times do |i|
    v.exec "SADD other:#{i} a"
    next unless [120, 126, 128, 254, 256, 400, 512, 599].include?(i + 60) || i == 599
    assert_equal users.map { |n| "u#{n}" }, users.map { |n| v.exec("HGET session:#{n} user") }
    users.each { |n| v.exec "HSET session:#{n} last #{i}" }
    assert_equal users.map { |n| ["user", "u#{n}", "last", i.to_s] }, users.map { |n| v.exec("HGETALL session:#{n}") }
  end
  v.close
end

VEDIS_FILE = "/tmp/mruby-vedis-test-file.db"

# Opens the file for the block: true makes a new one, and :last removes it after that
def vedis_file(new = false)
  VedisHelper.unlink VEDIS_FILE if new == true
  v = Vedis.new VEDIS_FILE
  yield v
ensure
  v.close
  VedisHelper.unlink VEDIS_FILE if new == :last
end

assert("Vedis, many changes of a file") do
  x = 2
  random = lambda do |n|
    x = (x * 1103515245 + 12345) & 0x7fffffff
    (x >> 8) % n
  end

  sizes = [nil] * 200
  vedis_file(true) do |v|
    1000.times do
      i = random.call(200)
      key = "key#{i}"
      if random.call(4) > 0
        sizes[i] = random.call(8000)
        v[key] = "v" * sizes[i]
      elsif sizes[i]
        assert_equal key, v.del(key)
        sizes[i] = nil
      end
    end
  end
  vedis_file(:last) do |v|
    200.times do |i|
      key = "key#{i}"
      assert_equal [key, !sizes[i].nil?], [key, v.exists?(key)]
      assert_equal [key, sizes[i]], [key, v[key].size] if sizes[i]
    end
  end
end

assert("Vedis, the tables of a file after it is opened again") do
  names = (0..11).map { |i| "f#{i}" }
  all = names.inject([]) { |list, name| list + [name, "v-" + name] }
  vedis_file(true) do |v|
    # tables whose names start alike
    names.each { |name| v.exec "HSET h #{name} v-#{name}" }
    ["h1", "h11", "h111", "1", "11", "115"].each do |table|
      ["a", "b"].each { |name| v.exec "HSET #{table} #{name} #{name}-of-#{table}" }
    end
    (0..11).each { |i| v.exec "SADD h m#{i}" }
    v.exec "LPUSH h one"
    v.exec "HSET ids 42 a"
    v["h"] = "a key"
  end
  2.times do |i|
    vedis_file do |v|
      assert_equal all, v.exec("HGETALL h")
      ["h1", "h11", "h111", "1", "11", "115"].each do |table|
        assert_equal ["a", "a-of-#{table}", "b", "b-of-#{table}"], v.exec("HGETALL #{table}")
      end
      assert_equal (0..11).map { |n| "m#{n}" }, v.exec("SMEMBERS h")
      assert_equal "one", v.exec("LINDEX h 0")
      assert_equal "a", v.exec("HGET ids 42")
      assert_equal "a key", v["h"]
      v.exec "HDEL h1 a"
      v.exec "HSET h1 a a-of-h1"
      v.exec "HDEL h1 b"
      v.exec "HSET h1 b b-of-h1"
    end
  end
  vedis_file(:last) { |v| assert_equal all, v.exec("HGETALL h") }
end

def vedis_be32(n)
  VedisHelper.bytes n, 4
end

def vedis_table_header(last_id, entries)
  "\xca\x10" + vedis_be32(last_id) + vedis_be32(entries)
end

def vedis_table_entry(id, key, value)
  "\xef\x32" + vedis_be32(id) + "\x02" + vedis_be32(key.size) + vedis_be32(value.size) + key + value
end

assert("Vedis, a key like that of a record of a table") do
  record = vedis_table_header(3, 3)
  vedis_file(true) do |v|
    v["vt1h"] = record
    v["vth10"] = vedis_table_entry(0, "user", "other")
    v["key"] = "value"
  end
  vedis_file do |v|
    assert_nil v.exec("HGET h user")
    assert_equal record, v["vt1h"]
    v.exec "HSET h user me"
  end
  vedis_file(:last) do |v|
    assert_equal ["user", "me"], v.exec("HGETALL h")
    assert_equal record, v["vt1h"]
    assert_equal "value", v["key"]
  end
end

assert("Vedis, the tables of a file from an earlier version") do
  vedis_file(true) do |v|
    v["vt:key"] = "value"
    # h with 12 entries and then h1 with 2, which have the keys of the entries 10 and 11 of h
    v["vt1h"] = vedis_table_header(12, 12)
    12.times { |i| v["vth1#{i}"] = vedis_table_entry(i, "f#{i}", "v#{i}") }
    v["vt1h1"] = vedis_table_header(2, 2)
    ["a", "b"].each_with_index { |name, i| v["vth11#{i}"] = vedis_table_entry(i, name, name * 3) }
    # an entry that was removed, and an integer key, which is not in the file
    v["vt2h1"] = vedis_table_header(3, 2)
    v["vth120"] = vedis_table_entry(0, "x", "1")
    v["vth122"] = vedis_table_entry(2, "z", "1")
    # enough records to fill several pages, which are read for the new keys
    300.times { |i| v["key#{i}"] = "v" * (300 + i % 7) }
    VedisHelper.delete v, "\0vtF"
  end
  2.times do
    vedis_file do |v|
      assert_equal ["a", "aaa", "b", "bbb"], v.exec("HGETALL h1")
      # the last two entries are lost, and those of h1 do not take their place
      assert_equal (0..9).inject([]) { |list, i| list + ["f#{i}", "v#{i}"] }, v.exec("HGETALL h")
      assert_equal ["x", "z"], v.exec("SMEMBERS h1")
      300.times { |i| assert_equal 300 + i % 7, v.strlen("key#{i}") }
      assert_equal "value", v["vt:key"]
      # the records have other keys now
      assert_false v.exists?("vt1h")
      assert_false v.exists?("vth110")
      v.exec "HSET h1 c ccc"
      v.exec "HDEL h1 c"
    end
  end
  vedis_file(:last) { |v| assert_equal ["a", "aaa", "b", "bbb"], v.exec("HGETALL h1") }
end

assert("Vedis, the keys of the tables are not those of the program") do
  vedis_file(true) do |v|
    v.exec "HSET h user me"
    ["\0vt", "\0vtF", "\0vtH1h", "\0vtx"].each do |key|
      assert_equal "", v[key]
      assert_false v.exists?(key)
      assert_equal 0, v.strlen(key)
      assert_equal "vedis error: Reserved key\n", vedis_error { v[key] = "a" }
      assert_equal "vedis error: Reserved key\n", vedis_error { v.append(key, "a") }
      assert_equal "vedis error: Reserved key\n", vedis_error { v.del(key) }
    end
    v["\0v"] = "a"
    assert_equal "a", v["\0v"]
  end
  vedis_file(:last) { |v| assert_equal "me", v.exec("HGET h user") }
end

assert("Vedis, long keys and values of a file") do
  # a page has 4096 bytes, and these records go into pages of their own
  keys = [1, 4000, 4069, 4078, 4079, 5000, 8166, 20000].map { |size| "k" * size }
  values = [0, 1, 4000, 4077, 9000]
  vedis_file(true) do |v|
    keys.each { |key| values.each { |size| v[key + size.to_s] = "v" * size } }
  end
  2.times do
    vedis_file do |v|
      keys.each { |key| values.each { |size| assert_equal "v" * size, v[key + size.to_s] } }
    end
  end
  vedis_file(:last) do |v|
    keys.each { |key| values.each { |size| v.del(key + size.to_s) } }
    keys.each { |key| values.each { |size| assert_false v.exists?(key + size.to_s) } }
  end
end

assert("Vedis#append to a value that ends with a page of the file") do
  # with a key of one byte, the first page has room for 4077 bytes of the value, and the next ones for 4088
  sizes = [4076, 4077, 4078, 4077 + 4088 - 1, 4077 + 4088, 4077 + 4088 + 1]
  vedis_file(true) do |v|
    sizes.each do |size|
      v["k"] = "v" * size
      3.times { v.append "k", "x" }
      v.append "k", "y" * 5000
      assert_equal "v" * size + "xxx" + "y" * 5000, v["k"]
    end
  end
  vedis_file(:last) { |v| assert_equal "v" * sizes[-1] + "xxx" + "y" * 5000, v["k"] }
end

assert("Vedis.new with a file that is not whole") do
  vedis_file(true) do |v|
    5.times { |i| v["key#{i}"] = "value#{i}" }
    v["long"] = "v" * 9000
    v["key4"] = ""
  end
  whole = VedisHelper.read(VEDIS_FILE)
  cell = whole.index("key0value0") - 26
  page = cell - cell % 4096
  here = cell % 4096
  free = page + (whole.getbyte(page + 2) << 8) + whole.getbyte(page + 3)

  damages = {
    "length of a key" => [0xffffffff, 0xffffffe8, 262145, 4096, 5000, 0].map { |n| [cell + 4, VedisHelper.bytes(n, 4)] },
    "length of a value" => [1 << 62, 0xffffffff, 4096, 9000].map { |n| [cell + 8, VedisHelper.bytes(n, 8)] },
    "next cell" => [0xffff, 0xfff0, 4090, 1, here].map { |n| [cell + 16, VedisHelper.bytes(n, 2)] },
    "overflow page" => [1, 2, 1 << 40].map { |n| [cell + 18, VedisHelper.bytes(n, 8)] },
    "first cell" => [0xffff, 0xfff0, 4080, 1].map { |n| [page, VedisHelper.bytes(n, 2)] },
    "first free block" => [0xffff, 0xfff0, 4095, 1, here].map { |n| [page + 2, VedisHelper.bytes(n, 2)] },
    "next free block" => [0xfff0, free - page].map { |n| [free, VedisHelper.bytes(n, 2)] },
    "size of a free block" => [0xffff, 0, 4096].map { |n| [free + 2, VedisHelper.bytes(n, 2)] },
    "next page of the map" => [1, 2, 1 << 40].map { |n| [4096 + 32, VedisHelper.bytes(n, 8)] },
    "number of records in the map" => [0xffffffff, 1000].map { |n| [4096 + 40, VedisHelper.bytes(n, 4)] },
    "size of a page" => [512, 8192, 4097, 0].map { |n| [23, VedisHelper.bytes(n, 4)] },
  }
  files = VedisHelper.open_files
  damages.each do |name, places|
    places.each do |offset, bytes|
      VedisHelper.write VEDIS_FILE, whole[0, offset] + bytes + whole[(offset + bytes.size)..-1]
      v = Vedis.new VEDIS_FILE
      5.times { |i| assert_true ["value#{i}", ""].include?(v["key#{i}"]), name unless name == "length of a value" && i == 0 }
      v["key0"]
      v["long"]
      v.exec "HGET h user"
      begin
        v["key1"] = "v" * 300
        v.append "key0", "v" * 3000
        v["long"] = "short"
        v.del "key2"
      rescue RuntimeError
      end
      begin
        v.close
      rescue RuntimeError
      end
    end
  end

  # each file is closed again, also when it cannot be read
  assert_equal files, VedisHelper.open_files

  VedisHelper.write VEDIS_FILE, whole
  vedis_file(:last) do |v|
    4.times { |i| assert_equal "value#{i}", v["key#{i}"] }
    assert_equal "v" * 9000, v["long"]
  end
end
