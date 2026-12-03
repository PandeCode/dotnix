-- the bit of the paperless-ngx rest api the plugin needs, with token auth:
-- https://docs.paperless-ngx.com/api/
local http = require("socket.http")
local ltn12 = require("ltn12")
local rapidjson = require("rapidjson")
local socket = require("socket")
local socketutil = require("socketutil")

local PaperlessClient = {
	page_size = 20,
}
PaperlessClient.__index = PaperlessClient

-- v10 is the default from paperless 3, and each version stays for a year
-- after the next: https://docs.paperless-ngx.com/api/#api-versioning
local accept = "application/json; version=10"
local fields = "id,title,created,archived_file_name,original_file_name"

function PaperlessClient.new(server, token)
	return setmetatable({ server = server:gsub("/+$", ""), token = token }, PaperlessClient)
end

local function escape(s)
	return (s:gsub("[^%w%-%._~]", function(c)
		return string.format("%%%02X", c:byte())
	end))
end

local function present(v)
	if v ~= nil and v ~= rapidjson.null then
		return v
	end
end

local function describe(code, status)
	if code == 401 or code == 403 then
		return "the token was refused"
	end
	if type(code) == "number" then
		return status or ("HTTP " .. code)
	end
	-- luasocket's own message, like "connection refused"
	return tostring(code)
end

function PaperlessClient:get(path, sink, block_timeout, total_timeout)
	socketutil:set_timeout(block_timeout, total_timeout)
	local code, _, status = socket.skip(
		1,
		http.request({
			url = self.server .. path,
			headers = {
				["Authorization"] = "Token " .. self.token,
				["Accept"] = accept,
			},
			sink = sink,
		})
	)
	socketutil:reset_timeout()
	if code == 200 then
		return true
	end
	return nil, describe(code, status)
end

-- the archived copy is a pdf with a text layer; without one the download is
-- the original, so it keeps the original's extension
local function extension(d)
	if present(d.archived_file_name) then
		return "pdf"
	end
	local ext = (present(d.original_file_name) or ""):match("%.(%w+)$")
	return ext and ext:lower() or "pdf"
end

local function toDocument(d)
	local title = present(d.title) or tostring(d.id)
	return {
		id = d.id,
		title = title,
		created = present(d.created),
		filename = title .. "." .. extension(d),
	}
end

-- a full text search, or the newest documents for an empty query. returns
-- one page of documents and whether there is another
function PaperlessClient:documents(query, page)
	local path = string.format(
		"/api/documents/?page=%d&page_size=%d&truncate_content=true&fields=%s&",
		page,
		self.page_size,
		fields
	) .. (query == "" and "ordering=-added" or "query=" .. escape(query))

	local body = {}
	-- sink.table also returns the table, which would land in block_timeout
	local ok, err = self:get(path, (ltn12.sink.table(body)))
	if not ok then
		return nil, err
	end
	local data = rapidjson.decode(table.concat(body))
	if type(data) ~= "table" or type(data.results) ~= "table" then
		return nil, "the server did not answer like paperless"
	end

	local docs = {}
	for i, d in ipairs(data.results) do
		docs[i] = toDocument(d)
	end
	return docs, present(data.next) ~= nil
end

function PaperlessClient:download(doc, path)
	local file, err = io.open(path, "wb")
	if not file then
		return nil, err
	end
	local ok
	ok, err = self:get(
		"/api/documents/" .. doc.id .. "/download/",
		ltn12.sink.file(file),
		socketutil.FILE_BLOCK_TIMEOUT,
		socketutil.FILE_TOTAL_TIMEOUT
	)
	if not ok then
		os.remove(path)
	end
	return ok, err
end

return PaperlessClient
