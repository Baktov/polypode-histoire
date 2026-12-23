-- Polypode Histoire: Graphiques — vue « Graphiques » de la fenêtre : niveau, niveau d'objet, temps joué

local _, ns = ...
local P = Polypode
local Font = P.Font or function(name) return name end -- police du thème Polypode (Polypode 2.36)
local L = ns.L
local H, F, G = ns.H, ns.F, ns.G -- outils de Histoire.lua, de Frise.lua et de GuildeVue.lua (chargés avant)

-- VUE « Graphiques » (1.40.0) : l'onglet Graphiques du site Histoire, dans le jeu, d'après le journal
-- (jours encore dans le fichier principal : pas ceux de l'archive). Bouton en haut à droite : tous les
-- personnages, une équipe de Polypode ou un seul personnage (choix de la session). Jusqu'à MAX_LINES
-- personnages, une courbe chacun ; au-delà, la moyenne. Puis temps joué par semaine et par
-- personnage, et répartition par niveau, classe et race (outils de GuildeVue.lua).

local MAX_LINES, MAX_WEEKS, TOP_PLAYED = 6, 26, 15
local PLOT_H, AXIS_W, DAY = 130, 40, 86400
local GREY = { 0.6, 0.6, 0.6 }

local panel, title, chooser, emptyText, page
local chosen -- { kind = "team" ou "char", key } ; nil : tous
local current -- modèle affiché (BuildModel)

-- MODÈLE ------------------------------------------------------------------------------------------

local function Identity(key)
	return ns.Identity and ns.Identity(key) or key
end

local function RaceName(key)
	local race = PolypodeHistoireData and PolypodeHistoireData.races and PolypodeHistoireData.races[key]
	return race and race.name or ""
end

-- Membres d'une équipe de Polypode connus du journal : { [identité] = true }.
local function TeamKeys(name, known)
	local keys
	for key in pairs(P.GetTeamMembers and P.GetTeamMembers(name) or {}) do
		local id = Identity(key)
		if known[id] then
			keys = keys or {}
			keys[id] = true
		end
	end
	return keys
end

-- Personnages du journal : { key, name (en couleur), plain, class, level, race, levels, ilvls }, points
-- { t, v } du plus ancien au plus récent ; avant sa première montée, le niveau d'où elle part.
local function ReadCharacters(days)
	local list, byKey = {}, {}
	local store = ns.GetDays()
	for _, day in ipairs(days) do
		for _, event in ipairs(store[day]) do
			local time, key, kind, fields = ns.Parse(event)
			key = key and Identity(key)
			if time and key then
				local char = byKey[key]
				if not char then
					local entry = ns.RosterEntry and ns.RosterEntry(key)
					local name = H.CharName(key)
					char = { key = key, name = name, plain = name:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""), first = time,
						class = entry and entry.class or "", level = entry and tonumber(entry.level), race = RaceName(key),
						levels = {}, ilvls = {} }
					byKey[key] = char
					list[#list + 1] = char
				end
				local value = (kind == "lvl" or kind == "ilvl") and tonumber(fields[4])
				if value then
					local points = kind == "lvl" and char.levels or char.ilvls
					if kind == "lvl" and #points == 0 and value > 1 and time > char.first then
						points[1] = { t = char.first, v = value - 1 }
					end
					points[#points + 1] = { t = time, v = value }
				end
			end
		end
	end
	local now = GetServerTime()
	for _, char in ipairs(list) do
		local last = char.levels[#char.levels]
		if last and (not char.level or char.level < last.v) then
			char.level = last.v
		elseif char.level and char.level > 0 and (not last or char.level > last.v) then
			char.levels[#char.levels + 1] = { t = last and now or char.first, v = char.level }
		end
	end
	table.sort(list, function(a, b)
		return a.plain < b.plain
	end)
	return list, byKey
end

local function BuildModel()
	local days = F.SortedDays()
	local everyone, byKey = ReadCharacters(days)
	local model = { everyone = everyone, byKey = byKey, chars = {}, keys = {}, played = {}, weeks = {}, total = 0 }
	local only = chosen and (chosen.kind == "team" and TeamKeys(chosen.key, byKey) or byKey[chosen.key] and { [chosen.key] = true })
	if not only then
		chosen = nil
	end
	for _, char in ipairs(everyone) do
		if not only or only[char.key] then
			model.chars[#model.chars + 1] = char
			model.keys[char.key] = true
		end
	end
	-- Temps joué par semaine (du lundi, semaines vides comprises, les MAX_WEEKS dernières) et en tout.
	local weeks, firstWeek = {}, nil
	for day, perChar in pairs(F.PlayedByDay(F.Intervals(days))) do
		local monday = F.AddDays(day, -((F.Weekday(day) + 6) % 7))
		for key, seconds in pairs(perChar) do
			if model.keys[key] and seconds > 0 then
				weeks[monday] = weeks[monday] or { total = 0, chars = {} }
				weeks[monday].total = weeks[monday].total + seconds
				weeks[monday].chars[key] = (weeks[monday].chars[key] or 0) + seconds
				model.played[key] = (model.played[key] or 0) + seconds
				model.total = model.total + seconds
				firstWeek = (not firstWeek or monday < firstWeek) and monday or firstWeek
			end
		end
	end
	if firstWeek then
		local today = ns.DayOf(GetServerTime())
		local monday = F.AddDays(today, -((F.Weekday(today) + 6) % 7))
		while monday >= firstWeek and #model.weeks < MAX_WEEKS do
			local week = weeks[monday] or { total = 0, chars = {} }
			week.day = monday
			table.insert(model.weeks, 1, week)
			monday = F.AddDays(monday, -7)
		end
	end
	return model
end

-- Valeur d'une série à un instant : le dernier point connu, nil avant le premier.
local function ValueAt(points, time)
	local value
	for _, point in ipairs(points) do
		if point.t > time then
			break
		end
		value = point.v
	end
	return value
end

-- Couleur d'une courbe : celle de la classe ; éclaircie puis assombrie pour deux de même classe.
local function LineColor(class, rank)
	local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
	local r, g, b = 1, 0.82, 0.2
	if color then
		r, g, b = color.r, color.g, color.b
	end
	if rank % 3 == 1 then
		return { r + (1 - r) * 0.55, g + (1 - g) * 0.55, b + (1 - b) * 0.55 }
	elseif rank % 3 == 2 then
		return { r * 0.6, g * 0.6, b * 0.6 }
	end
	return { r, g, b }
end

-- Courbes d'une progression (field : levels ou ilvls) : { series, first, last, average }, nil si rien
-- n'a changé. series = { { name, color, points } }.
local function Progress(field, width)
	local known, changed, first = {}, false, nil
	for _, char in ipairs(current.chars) do
		local points = char[field]
		if #points > 0 then
			known[#known + 1] = char
			changed = changed or #points > 1
			first = math.min(first or points[1].t, points[1].t)
		end
	end
	local last = GetServerTime()
	if not changed or last - first < DAY then
		return nil
	end
	if #known <= MAX_LINES then
		local series, ranks = {}, {}
		for _, char in ipairs(known) do
			ranks[char.class] = (ranks[char.class] or -1) + 1
			series[#series + 1] = { name = char.plain, color = LineColor(char.class, ranks[char.class]), points = char[field] }
		end
		return { series = series, first = first, last = last }
	end
	-- Moyenne : un point par jour au plus, et au plus un pour 4 px ; chacun compté dès son premier point.
	local points = {}
	local step = math.max(DAY, (last - first) / math.max(2, width / 4))
	local time = first
	while true do
		local sum, count = 0, 0
		for _, char in ipairs(known) do
			local value = ValueAt(char[field], time)
			if value then
				sum, count = sum + value, count + 1
			end
		end
		points[#points + 1] = { t = time, v = sum / count, count = count }
		if time >= last then
			break
		end
		time = math.min(last, time + step)
	end
	return { series = { { name = L["Moyenne"], color = G.GOLD, points = points } }, first = first, last = last, average = true }
end

-- GRAPHIQUES --------------------------------------------------------------------------------------

-- Cadre d'un graphique : fond, repère vertical et infobulle suivant la souris (plot.Hover(x) remplit
-- l'infobulle et renvoie la position du repère).
local function CreatePlot(canvas)
	local plot = CreateFrame("Frame", nil, canvas)
	plot:SetHeight(PLOT_H)
	plot:EnableMouse(true)
	local back = plot:CreateTexture(nil, "BACKGROUND")
	back:SetAllPoints()
	back:SetColorTexture(1, 1, 1, 0.04)
	plot.grid = G.Pool(function()
		local line = plot:CreateTexture(nil, "BORDER")
		line:SetColorTexture(1, 1, 1, 0.1)
		line:SetHeight(1)
		return line
	end)
	plot.lines = G.Pool(function()
		local line = plot:CreateLine(nil, "ARTWORK")
		line:SetThickness(2)
		return line
	end)
	plot.columns = G.Pool(function()
		return plot:CreateTexture(nil, "ARTWORK")
	end)
	local cursor = plot:CreateTexture(nil, "OVERLAY")
	cursor:SetColorTexture(1, 1, 1, 0.4)
	cursor:SetWidth(1)
	cursor:Hide()
	local lastX
	local function Track(self)
		local x = math.floor(GetCursorPosition() / self:GetEffectiveScale() - (self:GetLeft() or 0))
		if x == lastX then
			return
		end
		lastX = x
		GameTooltip:SetOwner(self, "ANCHOR_NONE")
		local at = self.Hover(math.max(0, math.min(self:GetWidth(), x)))
		GameTooltip:SetPoint("BOTTOM", self, "TOPLEFT", at, 4)
		cursor:ClearAllPoints()
		cursor:SetPoint("TOPLEFT", at, 0)
		cursor:SetPoint("BOTTOMLEFT", at, 0)
		cursor:Show()
		H.ShowTooltip()
	end
	local function Leave(self)
		self:SetScript("OnUpdate", nil)
		lastX = nil
		cursor:Hide()
		GameTooltip:Hide()
	end
	plot:SetScript("OnEnter", function(self)
		self:SetScript("OnUpdate", Track)
	end)
	plot:SetScript("OnLeave", Leave)
	plot:SetScript("OnHide", Leave)
	return plot
end

local function BuildPage()
	local scroll, canvas = G.ScrollCanvas(page)
	local headings = G.TextPool(canvas, "GameFontNormal")
	local labels = G.TextPool(canvas, "GameFontHighlightSmall")
	local bars = G.BarPool(canvas)
	local plots = { levels = CreatePlot(canvas), ilvls = CreatePlot(canvas), weeks = CreatePlot(canvas) }

	local function Heading(text, x, y)
		local heading = headings.Acquire()
		heading:SetText(text)
		heading:ClearAllPoints()
		heading:SetPoint("TOPLEFT", x, -y)
	end
	local function Label(text, color, point, x, y)
		local label = labels.Acquire()
		label:SetText(text)
		label:SetTextColor(color[1], color[2], color[3])
		label:ClearAllPoints()
		label:SetPoint(point, canvas, "TOPLEFT", x, -y)
		return label
	end
	-- Pose un graphique : trois graduations (textes du bas vers le haut), dates de début et de fin.
	local function Place(plot, width, y, ticks, first, last)
		plot:ClearAllPoints()
		plot:SetPoint("TOPLEFT", AXIS_W, -y)
		plot:SetWidth(width)
		plot:Show()
		for i = 0, 2 do
			local height = PLOT_H * i / 2
			local line = plot.grid.Acquire()
			line:ClearAllPoints()
			line:SetPoint("BOTTOMLEFT", 0, height)
			line:SetPoint("BOTTOMRIGHT", 0, height)
			Label(ticks[i + 1], GREY, "RIGHT", AXIS_W - 4, y + PLOT_H - height)
		end
		Label(G.DateText(first), GREY, "TOPLEFT", AXIS_W, y + PLOT_H + 3)
		Label(G.DateText(last), GREY, "TOPRIGHT", AXIS_W + width, y + PLOT_H + 3)
	end

	-- Progression : légende, puis courbes (en escalier, sauf la moyenne). Renvoie le bas.
	local function DrawProgress(plot, text, field, width, y)
		local plotWidth = width - AXIS_W - 6
		local progress = Progress(field, plotWidth)
		if not progress then
			return y
		end
		local function Format(value)
			return progress.average and ("%.1f"):format(value) or ("%d"):format(value)
		end
		Heading(text, 0, y)
		y = y + 20
		local x = 0
		for _, series in ipairs(progress.series) do
			local points = series.points
			local label = Label(series.name .. " |cffffffff" .. Format(points[#points].v) .. "|r", series.color, "TOPLEFT", x, y)
			local labelWidth = math.ceil(label:GetStringWidth()) + 14
			if x > 0 and x + labelWidth > width then
				x, y = 0, y + 14
				label:ClearAllPoints()
				label:SetPoint("TOPLEFT", canvas, "TOPLEFT", 0, -y)
			end
			x = x + labelWidth
		end
		y = y + 20
		local all = {}
		for _, series in ipairs(progress.series) do
			for _, point in ipairs(series.points) do
				all[#all + 1] = point
			end
		end
		local low, high = G.Bounds(all, "v", 4)
		local first, last = progress.first, progress.last
		Place(plot, plotWidth, y, { ("%.0f"):format(low), ("%.0f"):format((low + high) / 2), ("%.0f"):format(high) },
			ns.DayOf(first), ns.DayOf(last))
		local function X(time)
			return math.max(0, math.min(1, (time - first) / (last - first))) * plotWidth
		end
		local function Segment(color, x1, y1, x2, y2)
			if x1 ~= x2 or y1 ~= y2 then
				local line = plot.lines.Acquire()
				line:SetColorTexture(color[1], color[2], color[3], 0.95)
				line:SetStartPoint("BOTTOMLEFT", plot, x1, y1)
				line:SetEndPoint("BOTTOMLEFT", plot, x2, y2)
			end
		end
		for _, series in ipairs(progress.series) do
			local px, py
			for _, point in ipairs(series.points) do
				local cx, cy = X(point.t), (point.v - low) / (high - low) * PLOT_H
				if px and progress.average then
					Segment(series.color, px, py, cx, cy)
				elseif px and cy ~= py then
					Segment(series.color, px, py, cx, py)
					Segment(series.color, cx, py, cx, cy)
				end
				if not px or progress.average or cy ~= py then
					px, py = cx, cy
				end
			end
			Segment(series.color, px, py, plotWidth, py)
		end
		plot.Hover = function(cx)
			-- Valeurs à la fin du jour montré (ou maintenant).
			local day = ns.DayOf(math.floor(first + cx / plotWidth * (last - first)))
			local stop = math.min(last, F.DayStart(F.AddDays(day, 1)) - 1)
			GameTooltip:AddLine(G.DateText(day))
			local rows = {}
			for _, series in ipairs(progress.series) do
				local value = ValueAt(series.points, stop)
				if value then
					rows[#rows + 1] = { series = series, value = value }
				end
			end
			table.sort(rows, function(a, b)
				if a.value ~= b.value then
					return a.value > b.value
				end
				return a.series.name < b.series.name
			end)
			for _, row in ipairs(rows) do
				local color = row.series.color
				GameTooltip:AddDoubleLine(row.series.name, Format(row.value), color[1], color[2], color[3], 1, 1, 1)
			end
			return cx
		end
		return y + PLOT_H + 26
	end

	local function DrawWeeks(plot, width, y)
		local weeks = current.weeks
		if #weeks == 0 then
			return y
		end
		Heading(L["Temps joué par semaine"], 0, y)
		y = y + 22
		local plotWidth = width - AXIS_W - 6
		local most = 0
		for _, week in ipairs(weeks) do
			most = math.max(most, week.total)
		end
		local hours = math.max(2, math.ceil(most / 7200) * 2)
		Place(plot, plotWidth, y, { "0", L["%d h"]:format(hours / 2), L["%d h"]:format(hours) }, weeks[1].day, weeks[#weeks].day)
		local slot = plotWidth / #weeks
		for i, week in ipairs(weeks) do
			if week.total > 0 then
				local column = plot.columns.Acquire()
				column:SetColorTexture(G.GOLD[1], G.GOLD[2], G.GOLD[3], 0.85)
				column:ClearAllPoints()
				column:SetPoint("BOTTOM", plot, "BOTTOMLEFT", (i - 0.5) * slot, 0)
				column:SetSize(math.max(2, math.min(24, slot - 2)), math.max(1, week.total / 3600 / hours * PLOT_H))
			end
		end
		plot.Hover = function(cx)
			local index = math.max(1, math.min(#weeks, math.floor(cx / slot) + 1))
			local week = weeks[index]
			GameTooltip:AddLine(L["Semaine du %s"]:format(G.DateText(week.day)))
			GameTooltip:AddLine(week.total > 0 and H.DurationText(week.total) or L["Pas joué"], 1, 1, 1)
			local keys = {}
			for key in pairs(week.chars) do
				keys[#keys + 1] = key
			end
			table.sort(keys, function(a, b)
				if week.chars[a] ~= week.chars[b] then
					return week.chars[a] > week.chars[b]
				end
				return a < b
			end)
			for i = 1, #keys > 1 and math.min(8, #keys) or 0 do
				GameTooltip:AddDoubleLine(H.CharName(keys[i]), H.DurationText(week.chars[keys[i]]), 1, 1, 1, 1, 1, 1)
			end
			if #keys > 8 then
				GameTooltip:AddLine(L["et %d de plus"]:format(#keys - 8), 0.7, 0.7, 0.7)
			end
			return (index - 0.5) * slot
		end
		return y + PLOT_H + 26
	end

	-- Bloc de barres « Temps joué » : les TOP_PLAYED personnages les plus joués.
	local function PlayedBlock()
		local list = {}
		for _, char in ipairs(current.chars) do
			local seconds = current.played[char.key]
			if seconds then
				list[#list + 1] = { label = char.plain, count = seconds, text = H.DurationText(seconds), names = {},
					color = LineColor(char.class, 0) }
			end
		end
		table.sort(list, function(a, b)
			if a.count ~= b.count then
				return a.count > b.count
			end
			return a.label < b.label
		end)
		for i = #list, TOP_PLAYED + 1, -1 do
			list[i] = nil
		end
		return { title = L["Temps joué : %s"]:format(H.DurationText(current.total)), bars = list }
	end

	function page.Render()
		for _, pool in ipairs({ headings, labels, bars }) do
			pool.Release()
		end
		for _, plot in pairs(plots) do
			plot.grid.Release()
			plot.lines.Release()
			plot.columns.Release()
			plot:Hide()
		end
		local width = math.max(300, scroll:GetWidth())
		local y = DrawProgress(plots.levels, L["Niveau"], "levels", width, 0)
		if y == 0 then
			Heading(L["Niveau"], 0, 0)
			Label(L["Aucune montée de niveau dans le journal."], GREY, "TOPLEFT", 0, 20)
			y = 44
		end
		y = DrawProgress(plots.ilvls, L["Niveau d'objet"], "ilvls", width, y)
		y = DrawWeeks(plots.weeks, width, y)
		local blocks = {}
		if current.total > 0 then
			blocks[1] = PlayedBlock()
		end
		if #current.chars > 1 then
			local members = {}
			for i, char in ipairs(current.chars) do
				members[i] = { name = char.plain, class = char.class, level = char.level, race = char.race }
			end
			for _, block in ipairs(G.Distributions(members)) do
				blocks[#blocks + 1] = block
			end
		end
		canvas:SetSize(width, G.DrawBlocks(blocks, #current.chars, width, y, Heading, bars))
	end
end

-- PANNEAU -----------------------------------------------------------------------------------------

local function Choose(button)
	local teams = {}
	for name in pairs(P.GetTeams and P.GetTeams() or {}) do
		if TeamKeys(name, current.byKey) then
			teams[#teams + 1] = name
		end
	end
	table.sort(teams)
	local open = P.ContextMenu or (MenuUtil and MenuUtil.CreateContextMenu)
	open(button, function(_, root)
		local function Add(menu, text, kind, key)
			menu:CreateRadio(text, function()
				return (chosen and chosen.kind) == kind and (chosen and chosen.key) == key
			end, function()
				chosen = kind and { kind = kind, key = key } or nil
				ns.RefreshCharts()
				return MenuResponse and MenuResponse.Close
			end)
		end
		root:CreateTitle(L["Personnages à afficher"])
		Add(root, L["Tous les personnages"])
		if #teams > 0 then
			local menu = root:CreateButton(L["Une équipe"])
			for _, name in ipairs(teams) do
				Add(menu, name, "team", name)
			end
		end
		local menu = root:CreateButton(L["Un personnage"])
		if menu.SetScrollMode then
			menu:SetScrollMode(400) -- longue liste : défile
		end
		for _, char in ipairs(current.everyone) do
			Add(menu, char.name, "char", char.key)
		end
	end)
end

function ns.BuildCharts(parent)
	panel = P.CreatePanel(parent, "")
	panel.header:SetText("")
	title = panel:CreateFontString(nil, "OVERLAY", Font("GameFontHighlightSmall"))
	title:SetPoint("TOPLEFT", 10, -10)
	title:SetJustifyH("LEFT")
	title:SetWordWrap(false)
	chooser = H.MakeButton(panel, L["Choisir..."], 70, Choose,
		L["Montrer tous les personnages, une équipe ou un seul personnage. Jusqu'à 6 personnages : une courbe chacun ; au-delà : la moyenne."])
	chooser:SetWidth(math.max(70, math.ceil(chooser:GetFontString():GetStringWidth()) + 14))
	chooser:SetPoint("TOPRIGHT", -8, -7)
	title:SetPoint("RIGHT", chooser, "LEFT", -8, 0)
	page = CreateFrame("Frame", nil, panel)
	page:SetPoint("TOPLEFT", 0, -32)
	page:SetPoint("BOTTOMRIGHT")
	BuildPage()

	emptyText = panel:CreateFontString(nil, "OVERLAY", Font("GameFontDisable"))
	emptyText:SetPoint("TOPLEFT", 14, -44)
	emptyText:SetPoint("RIGHT", -14, 0)
	emptyText:SetJustifyH("LEFT")
	emptyText:SetText(L["Aucun événement noté pour l'instant."])

	-- Largeur ou hauteur changée : page redessinée, une fois par image.
	local pending
	panel:SetScript("OnSizeChanged", function()
		if pending or not panel:IsVisible() then
			return
		end
		pending = true
		C_Timer.After(0, function()
			pending = nil
			if panel:IsVisible() and current and #current.chars > 0 then
				page.Render()
			end
		end)
	end)
	if P.SkinPanel then
		P.SkinPanel(panel)
	end
	return panel
end

-- Relit le journal et redessine la vue, si elle est affichée.
function ns.RefreshCharts()
	if not panel or not panel:IsVisible() then
		return
	end
	current = BuildModel()
	local count = #current.chars
	emptyText:SetShown(count == 0)
	page:SetShown(count > 0)
	chooser:SetShown(count > 0)
	if not chosen then
		title:SetText(L["Tous les personnages"] .. " (" .. count .. ")")
	elseif chosen.kind == "team" then
		title:SetText(L["Équipe « %s »"]:format(chosen.key) .. " (" .. count .. ")")
	else
		title:SetText(current.byKey[chosen.key].name)
	end
	if count > 0 then
		page.Render()
	end
end
