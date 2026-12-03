local ConfirmBox = require("ui/widget/confirmbox")
local DataStorage = require("datastorage")
local InfoMessage = require("ui/widget/infomessage")
local InputDialog = require("ui/widget/inputdialog")
local LuaSettings = require("luasettings")
local Menu = require("ui/widget/menu")
local MultiInputDialog = require("ui/widget/multiinputdialog")
local NetworkMgr = require("ui/network/manager")
local PaperlessClient = require("PaperlessClient")
local UIManager = require("ui/uimanager")
local WidgetContainer = require("ui/widget/container/widgetcontainer")
local filemanagerutil = require("apps/filemanager/filemanagerutil")
local lfs = require("libs/libkoreader-lfs")
local util = require("util")
local T = require("ffi/util").template
local _ = require("gettext")

local Paperless = WidgetContainer:extend({
	name = "paperless",
	is_doc_only = false,
})

function Paperless:init()
	self.settings = LuaSettings:open(DataStorage:getSettingsDir() .. "/paperless.lua")
	self.ui.menu:registerToMainMenu(self)
end

function Paperless:client()
	local server, token = self.settings:readSetting("server"), self.settings:readSetting("token")
	if server and token then
		return PaperlessClient.new(server, token)
	end
end

function Paperless:folder()
	return self.settings:readSetting("folder") or filemanagerutil.getDefaultDir()
end

function Paperless:addToMainMenu(menu_items)
	local signed_in = function()
		return self:client() ~= nil
	end
	menu_items.paperless = {
		text = _("Paperless"),
		sorting_hint = "search",
		sub_item_table = {
			{
				text = _("Search documents"),
				enabled_func = signed_in,
				callback = function()
					self:showSearch()
				end,
			},
			{
				text = _("Recently added"),
				enabled_func = signed_in,
				callback = function()
					self:showResults("")
				end,
			},
			{
				text = _("Server and token"),
				keep_menu_open = true,
				callback = function()
					self:showServer()
				end,
			},
			{
				text_func = function()
					return T(_("Download folder: %1"), self:folder())
				end,
				keep_menu_open = true,
				callback = function(touchmenu)
					filemanagerutil.showChooseDialog(_("Download folder:"), function(path)
						self.settings:saveSetting("folder", path):flush()
						touchmenu:updateItems()
					end, self:folder())
				end,
			},
		},
	}
end

function Paperless:showServer()
	local dialog
	dialog = MultiInputDialog:new({
		title = _("Paperless server"),
		fields = {
			{
				text = self.settings:readSetting("server") or "https://",
				hint = "https://papers.example.org",
			},
			{
				text = self.settings:readSetting("token") or "",
				hint = _("API token, from My Profile"),
				text_type = "password",
			},
		},
		buttons = {
			{
				{
					text = _("Cancel"),
					id = "close",
					callback = function()
						UIManager:close(dialog)
					end,
				},
				{
					text = _("Save"),
					is_enter_default = true,
					callback = function()
						local server, token = unpack(dialog:getFields())
						self.settings:saveSetting("server", util.trim(server))
						self.settings:saveSetting("token", util.trim(token)):flush()
						UIManager:close(dialog)
					end,
				},
			},
		},
	})
	UIManager:show(dialog)
	dialog:onShowKeyboard()
end

function Paperless:showSearch()
	local dialog
	dialog = InputDialog:new({
		title = _("Search Paperless"),
		input = self.last_query,
		input_hint = _("words, or tag:school correspondent:bank"),
		buttons = {
			{
				{
					text = _("Cancel"),
					id = "close",
					callback = function()
						UIManager:close(dialog)
					end,
				},
				{
					text = _("Search"),
					is_enter_default = true,
					callback = function()
						local query = util.trim(dialog:getInputText())
						if query ~= "" then
							UIManager:close(dialog)
							self.last_query = query
							self:showResults(query)
						end
					end,
				},
			},
		},
	})
	UIManager:show(dialog)
	dialog:onShowKeyboard()
end

local function showError(err)
	UIManager:show(InfoMessage:new({ text = T(_("Paperless: %1"), err) }))
end

-- runs work once online, with a message up while it blocks the ui
local function online(message, work)
	NetworkMgr:runWhenOnline(function()
		UIManager:show(InfoMessage:new({ text = message, timeout = 1 }))
		UIManager:scheduleIn(1, work)
	end)
end

function Paperless:showResults(query)
	local client = self:client()
	local title = query == "" and _("Recently added") or query
	local items, page, menu = {}, 0, nil

	local function more()
		page = page + 1
		local docs, more_left = client:documents(query, page)
		if not docs then
			return showError(more_left)
		end
		-- the old "more" entry goes, the next page takes its place
		if items[#items] and items[#items].more then
			table.remove(items)
		end
		for i = 1, #docs do
			local doc = docs[i]
			table.insert(items, {
				text = doc.title,
				mandatory = doc.created,
				callback = function()
					self:fetch(client, doc, menu)
				end,
			})
		end
		if more_left then
			table.insert(items, {
				text = _("More results"),
				more = true,
				callback = function()
					online(_("Loading..."), more)
				end,
			})
		end
		if not menu then
			if #items == 0 then
				return showError(T(_("nothing found for %1"), title))
			end
			menu = Menu:new({
				title = title,
				item_table = items,
				covers_fullscreen = true,
				is_borderless = true,
				is_popout = false,
				title_bar_fm_style = true,
			})
			UIManager:show(menu)
		else
			menu:switchItemTable(nil, items, #items - #docs)
		end
	end

	online(_("Searching..."), more)
end

function Paperless:open(path, menu)
	UIManager:close(menu)
	if self.ui.document then
		self.ui:switchDocument(path)
	else
		self.ui:openFile(path)
	end
end

function Paperless:fetch(client, doc, menu)
	local folder = self:folder()
	local path = folder .. "/" .. util.getSafeFilename(doc.filename, folder)

	local function download()
		online(_("Downloading..."), function()
			local ok, err = client:download(doc, path)
			if not ok then
				return showError(err)
			end
			UIManager:show(ConfirmBox:new({
				text = T(_("Saved to %1"), path),
				ok_text = _("Read now"),
				cancel_text = _("Close"),
				ok_callback = function()
					self:open(path, menu)
				end,
			}))
		end)
	end

	if lfs.attributes(path, "mode") == "file" then
		UIManager:show(ConfirmBox:new({
			text = T(_("%1 is already downloaded."), path),
			ok_text = _("Read it"),
			ok_callback = function()
				self:open(path, menu)
			end,
			other_buttons = {
				{
					{
						text = _("Download again"),
						callback = download,
					},
				},
			},
		}))
	else
		download()
	end
end

return Paperless
