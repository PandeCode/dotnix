-- PaperlessClient against a stand-in for luasocket's http.request.
-- run from the repo root: luajit test/client_test.lua
package.path = "paperless.koplugin/?.lua;" .. package.path

local sent, reply
package.loaded["socket.http"] = {
	request = function(req)
		sent = req
		if reply.error then
			return nil, reply.error
		end
		req.sink(reply.body)
		req.sink(nil)
		return 1, reply.code, {}, reply.status
	end,
}
package.loaded["socketutil"] = {
	set_timeout = function(_, block, total)
		assert(block == nil or type(block) == "number", "block_timeout is a " .. type(block))
		assert(total == nil or type(total) == "number", "total_timeout is a " .. type(total))
	end,
	reset_timeout = function() end,
	FILE_BLOCK_TIMEOUT = 15,
	FILE_TOTAL_TIMEOUT = 60,
}

local PaperlessClient = require("PaperlessClient")
local client = PaperlessClient.new("https://papers.example.org/", "abc")

local failed = 0
local function test(name, fn)
	local ok, err = pcall(fn)
	print((ok and "ok   " or "FAIL ") .. name .. (ok and "" or "\n     " .. tostring(err)))
	if not ok then
		failed = failed + 1
	end
end

local function eq(got, want)
	if got ~= want then
		error(string.format("got %s, want %s", tostring(got), tostring(want)), 2)
	end
end

local function read(path)
	local file = io.open(path, "rb")
	if not file then
		return nil
	end
	local text = file:read("*a")
	file:close()
	return text
end

local page = -- json
	[[{
  "count": 23,
  "next": "http://papers.example.org/api/documents/?page=2",
  "results": [
    {"id": 7, "title": "Lease 2024", "created": "2024-05-01",
     "archived_file_name": "2024/Landlord/Lease 2024.pdf", "original_file_name": "lease.PDF"},
    {"id": 9, "title": "Notes", "created": "2025-01-02",
     "archived_file_name": null, "original_file_name": "notes.docx"},
    {"id": 11, "title": null, "created": null,
     "archived_file_name": null, "original_file_name": null}
  ]
}]]

test("search sends the query, token and api version", function()
	reply = { code = 200, body = page }
	client:documents("tag:school bills", 1)
	eq(
		sent.url,
		"https://papers.example.org/api/documents/?page=1&page_size=20&truncate_content=true"
			.. "&fields=id,title,created,archived_file_name,original_file_name&query=tag%3Aschool%20bills"
	)
	eq(sent.headers["Authorization"], "Token abc")
	eq(sent.headers["Accept"], "application/json; version=10")
end)

test("search reads documents and the next page", function()
	reply = { code = 200, body = page }
	local docs, more = client:documents("lease", 1)
	eq(#docs, 3)
	eq(more, true)
	eq(docs[1].filename, "Lease 2024.pdf")
	eq(docs[1].created, "2024-05-01")
	eq(docs[2].filename, "Notes.docx")
	eq(docs[3].title, "11")
	eq(docs[3].created, nil)
	eq(docs[3].filename, "11.pdf")
end)

test("an empty query lists the newest documents", function()
	reply = { code = 200, body = [[{"count": 0, "next": null, "results": []}]] }
	local docs, more = client:documents("", 2)
	eq(sent.url:match("&ordering=%-added$") ~= nil, true)
	eq(sent.url:match("page=2&") ~= nil, true)
	eq(#docs, 0)
	eq(more, false)
end)

test("a refused token says so", function()
	reply = { code = 401, body = [[{"detail": "Invalid token."}]], status = "HTTP/1.1 401 Unauthorized" }
	local docs, err = client:documents("x", 1)
	eq(docs, nil)
	eq(err, "the token was refused")
end)

test("a page that is not paperless's is an error", function()
	reply = { code = 200, body = "<html>sign in</html>" }
	local docs, err = client:documents("x", 1)
	eq(docs, nil)
	eq(err, "the server did not answer like paperless")
end)

test("a network failure passes luasocket's message on", function()
	reply = { error = "connection refused" }
	local docs, err = client:documents("x", 1)
	eq(docs, nil)
	eq(err, "connection refused")
end)

test("download writes the file", function()
	local path = os.tmpname()
	reply = { code = 200, body = "%PDF-1.7 body" }
	local ok = client:download({ id = 7 }, path)
	eq(ok, true)
	eq(sent.url, "https://papers.example.org/api/documents/7/download/")
	eq(read(path), "%PDF-1.7 body")
	os.remove(path)
end)

test("a failed download leaves no file", function()
	local path = os.tmpname()
	reply = { code = 404, body = "not found", status = "HTTP/1.1 404 Not Found" }
	local ok, err = client:download({ id = 8 }, path)
	eq(ok, nil)
	eq(err, "HTTP/1.1 404 Not Found")
	eq(read(path), nil)
end)

os.exit(failed == 0 and 0 or 1)
