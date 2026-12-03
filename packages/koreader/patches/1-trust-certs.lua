-- adds every certificate in koreader/certs/ to the bundle koreader checks
-- https servers against, for servers signed by your own CA. an update puts
-- back a fresh bundle, so this runs on every start and adds what is missing.
-- luasec looks for data/ca-bundle.crt relative to where koreader runs:
-- https://github.com/koreader/koreader-base/blob/master/thirdparty/luasec/ca_bundle.patch
local DataStorage = require("datastorage")
local lfs = require("libs/libkoreader-lfs")
local logger = require("logger")

local bundle_path = "data/ca-bundle.crt"
local certs = DataStorage:getDataDir() .. "/certs"

local function read(path)
	local file = assert(io.open(path, "rb"))
	local text = file:read("*a")
	file:close()
	return text
end

if lfs.attributes(certs, "mode") ~= "directory" or lfs.attributes(bundle_path, "mode") ~= "file" then
	return
end

local bundle = read(bundle_path)
local missing = {}
for name in lfs.dir(certs) do
	if name:match("%.crt$") or name:match("%.pem$") then
		local cert = read(certs .. "/" .. name)
		if not bundle:find(cert, 1, true) then
			table.insert(missing, cert)
			logger.info("trust-certs: adding", name)
		end
	end
end

if #missing > 0 then
	local file = assert(io.open(bundle_path, "ab"))
	file:write("\n", table.concat(missing, "\n"))
	file:close()
end
