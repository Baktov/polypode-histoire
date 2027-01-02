-- Polypode Histoire: GuildeVue — vue « Guilde » de la fenêtre : chronique, membres, frise, graphiques

local _, ns = ...
local P = Polypode
local Font = P.Font or function(name) return name end -- police du thème Polypode (Polypode 2.36)
local L = ns.L
local H, F = ns.H, ns.F -- outils de Histoire.lua et de Frise.lua (chargés avant ce fichier)

-- VUE « Guilde » (1.39.0) : les onglets de guilde du site Histoire, dans le jeu, d'après les relevés
-- de Guilde.lua (ns.GuildRecords : ceux des personnages de ce PC, jamais ceux des autres joueurs).
-- Guilde montrée : celle du personnage joué ; bouton à son nom en haut à droite pour en choisir une
-- autre s'il y en a plusieurs (choix de la session). Quatre pages :
--   Chronique : message du jour, à venir (calendrier), puis les faits jour par jour (Liste.lua) ;
--   Membres : liste triable (clic sur un titre de colonne) ;
--   Frise : grades à cocher, une piste par type de fait (LANES), à toutes les échelles ;
--   Graphiques : grades à cocher, niveau moyen et nombre de membres au fil des jours, niveau moyen de
--     chaque grade, répartitions. Les grades décochés (offRanks) valent pour les deux pages.
-- Fait = { kind, day, time, stamp, timeText, note, text, icon, weight, lane, title, short } ; stamp faux :
-- seul le jour est connu ; lane, title, short : piste et textes courts de la frise (qui, quoi) ; lane nil :
-- pas dans la frise (invitations) ; members : noms des membres concernés (filtre des grades ; nil : la guilde) ; up : moitié haute de sa piste ; from, level, class : courbes de niveau. Au contraire du site, la courbe compte les membres et les grades réels de chaque jour.

local CLUSTER_PX, LABEL_PX, LABEL_MIN = 30, 110, 44 -- LABEL_MIN : colonne plus étroite, pas de texte
local ICON, BIG_ICON, LANE_ICON = 22, 30, 16
local AXIS_H = 18 -- dates, sous les pistes
local NAMES_MAX = 0.25 -- colonne des noms des pistes : part de la largeur, au plus
local WEEK_MIN = 26 -- « Tous » : semaines plus étroites, une colonne par mois
local DARK = { 0.08, 0.06, 0.04 } -- contour des points
local GREEN, RED = { 0.45, 0.85, 0.4 }, { 0.92, 0.42, 0.36 } -- liserés : arrivées, départs
local TOOLTIP_MAX = 12
local GOLD, BLUE = { 1, 0.82, 0.2 }, { 0.4, 0.7, 1 }
local MAX_LEVEL = H.IS_RETAIL and 90 or 60
local LOCKPICKING, DEFENSE = "633", "95"
local ICONS = {
	membre = "inv_shirt_guildtabard_01", calendrier = "inv_misc_note_06", hautfait = "achievement_general",
	niveau = "achievement_level_80", metier = "trade_blacksmithing", objet = "inv_misc_bag_10",
	grade = "inv_crown_01", party = "achievement_dungeon_gloryofthehero", raid = "achievement_boss_ragnaros",
}

local panel, tabs, pages, guildButton, emptyText
local chosen -- clé de la guilde choisie au menu (nil : celle du personnage joué)
local current -- modèle affiché (BuildModel)
local currentTab = "chronique"
local closed = {} -- [clé] = true / false : replis de la chronique (session)
local offRanks = {} -- [grade] = true : grades décochés de la frise et des graphiques (session)
local FORMER = "\1anciens" -- grade des personnes qui ne sont plus dans la guilde (frise)
-- Courbes par grade : couleur selon la place du grade, gardée quand d'autres sont décochés.
local RANK_COLORS = { { 1, 0.82, 0.2 }, { 0.4, 0.7, 1 }, { 0.45, 0.85, 0.4 }, { 0.95, 0.45, 0.4 }, { 0.75, 0.55, 1 },
	{ 1, 0.6, 0.2 }, { 0.35, 0.85, 0.85 }, { 1, 0.55, 0.8 }, { 0.75, 0.75, 0.75 }, { 0.7, 0.85, 0.25 } }
local sortKey, sortDown = "level", true
local friseState = { scale = "semaine" }
local Render -- redessine la page affichée

local function Strip(name)
	return (name:gsub("%-.*$", ""))
end

local function Mix(count, total)
	return total > 0 and math.floor(count / total * 100 + 0.5) or 0
end

-- MODÈLE ------------------------------------------------------------------------------------------

local function ReadMembers(entry)
	local members, classes = {}, {}
	for _, line in ipairs(entry.members or {}) do
		local name, race, class, level, rank, index, prof1, prof2 = strsplit("~", line)
		local member = { full = name, name = Strip(name), race = race or "", class = class or "",
			level = tonumber(level) or 0, rank = rank or "", rankIndex = tonumber(index) or 99 }
		local professions = {}
		for _, profession in ipairs({ prof1 or "", prof2 or "" }) do
			if profession ~= "" then
				professions[#professions + 1] = profession
			end
		end
		member.professions = table.concat(professions, ", ")
		member.legacy = entry.legacy and entry.legacy[name]
		for _, skill in ipairs(entry.skills and entry.skills[name] or {}) do
			local id, value, max, label = strsplit("~", skill)
			member.skills = member.skills or {}
			table.insert(member.skills, { id = id, value = tonumber(value) or 0, max = max or "", label = label or "" })
			if id == LOCKPICKING then
				member.lockpicking = tonumber(value)
			end
		end
		members[#members + 1] = member
		classes[member.full], classes[member.name] = member.class, member.class
	end
	return members, classes
end

local function ClassText(text, class)
	local color = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
	return color and color.WrapTextInColorCode and color:WrapTextInColorCode(text) or text
end

-- Faits de la guilde : { faits passés, du plus ancien au plus récent }, { à venir }.
local function ReadFacts(entry, history, classes)
	local facts, upcoming = {}, {}
	local today = ns.DayOf(GetServerTime())
	local function Who(name, fallback)
		if not name or name == "" then
			return fallback or L["Un membre"]
		end
		return ClassText(Strip(name), classes[name] or classes[Strip(name)])
	end
	-- gap : précision de l'heure en secondes ; nil : seul le jour est connu.
	local function Add(kind, day, time, gap, text, icon, weight, lane, title, short)
		local timeText, note = "", nil
		if gap and gap < 60 then
			timeText = date("%H:%M", time)
		elseif gap and gap <= 86400 then
			timeText = "~" .. L["%d h"]:format(tonumber(date("%H", time)))
			note = L["Heure approchée."]
		elseif gap then
			note = L["Date approchée."]
		end
		facts[#facts + 1] = { kind = kind, day = day, time = time, stamp = gap ~= nil and gap <= 86400,
			timeText = timeText, note = note, text = text, icon = icon, weight = weight,
			lane = lane, title = title, short = short }
		return facts[#facts]
	end
	-- Journal des membres : temps écoulé à la lecture ; à l'heure près sur un mois, au mois près au-delà.
	local at = tonumber(entry.at) or GetServerTime()
	for _, line in ipairs(entry.log or {}) do
		local y, m, d, h, kind, p1, p2, rank = strsplit("~", line)
		y, m, d, h = tonumber(y) or 0, tonumber(m) or 0, tonumber(d) or 0, tonumber(h) or 0
		local time = at - ((y * 365 + m * 30 + d) * 24 + h) * 3600
		local text, title, short = nil, Who(p2), nil
		if kind == "join" then
			text = L["%s rejoint la guilde"]:format(Who(p1))
			title, short = Who(p1), L["arrivée"]
		elseif kind == "quit" then
			text = L["%s quitte la guilde"]:format(Who(p1))
			title, short = Who(p1), L["départ"]
		elseif kind == "invite" then
			text = L["%s invite %s"]:format(Who(p1), Who(p2))
		elseif kind == "remove" then
			text = L["%s renvoie %s"]:format(Who(p1), Who(p2))
			short = L["renvoi"]
		elseif kind == "promote" then
			text = L["%s promeut %s au grade %s"]:format(Who(p1), Who(p2), rank or "")
			short = rank or ""
		elseif kind == "demote" then
			text = L["%s rétrograde %s au grade %s"]:format(Who(p1), Who(p2), rank or "")
			short = rank or ""
		end
		if text then
			local rankChange = kind == "promote" or kind == "demote"
			local fact = Add("membre", ns.DayOf(time), time, (y > 0 or m > 0) and 30 * 86400 or 3600, text, ICONS.membre,
				kind == "invite" and 3 or 6,
				rankChange and "grade" or kind ~= "invite" and "membre" or nil, title, short)
			fact.up = kind == "join" or kind == "promote"
			fact.members = { (kind == "join" or kind == "quit" or kind == "invite") and p1 or p2 }
		end
	end
	for _, line in pairs(entry.news or {}) do
		local day, kind, who, _, what = strsplit("~", line)
		kind, what = tonumber(kind), what or ""
		local member, text = Who(who, L["La guilde"]), nil
		if kind == 0 then
			text = L["Haut fait de guilde : %s"]:format(what)
		elseif kind == 1 then
			text = L["%s obtient le haut fait %s"]:format(member, what)
		elseif kind == 2 then
			text = L["%s vainc %s"]:format(member, what)
		elseif kind == 3 then
			text = L["%s obtient %s"]:format(member, what)
		elseif kind == 4 then
			text = L["%s fabrique %s"]:format(member, what)
		elseif kind == 5 then
			text = L["%s achète %s"]:format(member, what)
		elseif kind == 6 then
			text = L["Niveau de guilde : %s"]:format(what)
		elseif kind == 7 then
			text = L["Création de la guilde"]
		elseif kind == 8 then
			text = L["%s obtient l'objet légendaire %s"]:format(member, what)
		elseif kind == 9 then
			text = L["Événement de guilde : %s"]:format(what)
		end
		if text and day:match("^%d%d%d%d%-%d%d%-%d%d$") then
			local fact = Add("nouvelle", day, F.DayStart(day) + 43200, nil, text, kind == 2 and ICONS.raid
				or kind <= 1 and ICONS.hautfait or ICONS.objet, (kind == 0 or kind == 2) and 6 or 3,
				kind == 2 and "sortie" or (kind <= 1 or kind == 6 or kind == 7 or kind == 9) and "hautfait" or "objet",
				(kind == 7 or kind == 6 or kind == 9) and L["La guilde"] or member, kind >= 6 and kind ~= 8 and text or what)
			if who and who ~= "" and kind ~= 0 and kind ~= 6 and kind ~= 7 and kind ~= 9 then
				fact.members = { who }
			end
		end
	end
	for _, line in pairs(entry.runs or {}) do
		local start, last, name, difficulty, kind, state, killed, total, size, list = strsplit("~", line)
		start, last = tonumber(start), tonumber(last)
		if start then
			local names, members = {}, {}
			for member in (list or ""):gmatch("[^,]+") do
				names[#names + 1] = Who(member)
				members[#members + 1] = member
			end
			local done, raid = state == "fin", kind == "raid"
			local place = name .. ((difficulty or "") ~= "" and " (" .. difficulty .. ")" or "")
			local text = (done and (raid and L["%s terminent le raid %s en guilde"] or L["%s terminent le donjon %s en guilde"])
				or raid and L["%s font une partie du raid %s en guilde"] or L["%s font une partie du donjon %s en guilde"])
				:format(table.concat(names, ", "), place)
			local details = {}
			if not done and (tonumber(killed) or 0) > 0 then
				details[1] = L["%s boss"]:format(killed .. ((tonumber(total) or 0) > 0 and "/" .. total or ""))
			end
			if last and last > start then
				details[#details + 1] = H.DurationText(last - start)
			end
			local others = (tonumber(size) or 0) - #names
			if others > 0 then
				details[#details + 1] = L["+%d hors guilde"]:format(others)
			end
			if #details > 0 then
				text = text .. " (" .. table.concat(details, ", ") .. ")"
			end
			Add("sortie", ns.DayOf(start), start, 0, text, raid and ICONS.raid or ICONS.party, done and 9 or 6,
				"sortie", name, done and L["terminé"] or L["en partie"]).members = members
		end
	end
	-- Changements relevés par l'addon ; plusieurs niveaux d'un membre le même jour : une seule ligne.
	local levels = {}
	for key, line in pairs(history.facts or {}) do
		local kind, name, what = strsplit("~", key)
		local time, from, gap = strsplit("~", line)
		time, gap = tonumber(time), math.max(60, tonumber(gap) or 0)
		if time and kind == "metier" then
			Add("metier", ns.DayOf(time), time, gap, L["%s apprend %s"]:format(Who(name), what), ICONS.metier, 3,
				"metier", Who(name), what).members = { name }
		elseif time and kind == "niveau" then
			local day, level = ns.DayOf(time), tonumber(what) or 0
			from = tonumber(from) or level - 1
			local known = levels[day .. name]
			if not known then
				levels[day .. name] = { name = name, day = day, time = time, gap = gap, level = level, from = from }
			else
				known.from = math.min(known.from, from)
				if level > known.level then
					known.level, known.time, known.gap = level, time, gap
				end
			end
		end
	end
	for _, up in pairs(levels) do
		local fact = Add("niveau", up.day, up.time, up.gap, L["%s passe au niveau %d (depuis %d)"]:format(Who(up.name), up.level,
			up.from), ICONS.niveau, 3, "niveau", Who(up.name), L["Niv. %s"]:format(up.level))
		fact.from, fact.level = up.from, up.level
		fact.members = { up.name }
		fact.class = classes[up.name] or classes[Strip(up.name)]
	end
	for _, line in ipairs(entry.calendar or {}) do
		local _, when, _, _, title = strsplit("~", line)
		local day = when and when:sub(1, 10)
		if day and day:match("^%d%d%d%d%-%d%d%-%d%d$") and day >= today then
			local hour = tonumber(when:sub(12, 13)) or 0
			upcoming[#upcoming + 1] = { kind = "calendrier", day = day, timeText = when:sub(12, 16), stamp = true,
				time = F.DayStart(day) + hour * 3600 + (tonumber(when:sub(15, 16)) or 0) * 60,
				text = L["« %s »"]:format(title or ""), icon = ICONS.calendrier, weight = 3,
				lane = "calendrier", title = title or "", short = when:sub(12, 16) }
		end
	end
	local function Older(a, b)
		if a.time ~= b.time then
			return a.time < b.time
		end
		return a.text < b.text
	end
	table.sort(facts, Older)
	table.sort(upcoming, Older)
	return facts, upcoming
end

-- Jours de l'historique : { { day, ranks = { [grade] = { somme, nombre } } } }, du plus ancien au plus récent.
local function ReadDays(history)
	local days = {}
	for day, line in pairs(history.days or {}) do
		local parts, ranks = { strsplit("~", line) }, {}
		for i = 2, #parts - 2, 3 do
			ranks[parts[i]] = { tonumber(parts[i + 1]) or 0, tonumber(parts[i + 2]) or 0 }
		end
		days[#days + 1] = { day = day, ranks = ranks }
	end
	table.sort(days, function(a, b)
		return a.day < b.day
	end)
	return days
end

-- Grades du plus haut au plus bas ; les anciens noms, vus seulement dans l'historique, à la fin.
local function RankList(members, days)
	local ranks, seen = {}, {}
	for _, member in ipairs(members) do
		if not seen[member.rank] then
			seen[member.rank] = { name = member.rank, index = member.rankIndex }
			ranks[#ranks + 1] = seen[member.rank]
		end
	end
	for _, day in ipairs(days) do
		for name in pairs(day.ranks) do
			if not seen[name] then
				seen[name] = { name = name, index = 100, old = true }
				ranks[#ranks + 1] = seen[name]
			end
		end
	end
	table.sort(ranks, function(a, b)
		if a.index ~= b.index then
			return a.index < b.index
		end
		return a.name < b.name
	end)
	return ranks
end

-- Grade d'aujourd'hui d'une personne ; FORMER si elle n'est plus dans la guilde.
local function RankOf(model, name)
	return model.rankOf[name] or model.rankOf[Strip(name)] or FORMER
end

-- Un fait est montré si l'un de ses membres a un grade coché ; ceux de la guilde entière, toujours.
local function FactShown(fact)
	if not fact.members or #fact.members == 0 or not next(offRanks) then
		return true
	end
	for _, name in ipairs(fact.members) do
		if not offRanks[RankOf(current, name)] then
			return true
		end
	end
	return false
end

-- Grades à cocher au-dessus de la frise : ceux d'aujourd'hui, puis les anciens membres s'il y en a.
local function TimelineRanks(model)
	local ranks, former = {}, false
	for _, rank in ipairs(model.ranks) do
		if not rank.old then
			ranks[#ranks + 1] = rank
		end
	end
	for _, fact in ipairs(model.facts) do
		for _, name in ipairs(fact.lane and fact.members or {}) do
			former = former or RankOf(model, name) == FORMER
		end
	end
	if former then
		ranks[#ranks + 1] = { name = FORMER, label = L["Anciens membres"], former = true }
	end
	return ranks
end

-- Guilde affichée : la choisie, sinon celle du personnage joué (même pas encore relevée), sinon le
-- relevé le plus récent.
local function BuildModel()
	local records = ns.GuildRecords()
	local mine = ns.CurrentGuildKey()
	local key = chosen and records[chosen] and chosen or mine
	if not key then
		for other, record in pairs(records) do
			if not key or (tonumber(record.entry.at) or 0) > (tonumber(records[key].entry.at) or 0) then
				key = other
			end
		end
	end
	local others = 0
	for other in pairs(records) do
		others = others + (other ~= key and 1 or 0)
	end
	local model = { key = key, mine = mine, records = records, several = others > 0 }
	local record = key and records[key]
	if record and #record.entry.members > 0 then
		local entry = record.entry
		model.entry = entry
		model.members, model.classes = ReadMembers(entry)
		model.facts, model.upcoming = ReadFacts(entry, record.history, model.classes)
		model.days = ReadDays(record.history)
		model.ranks = RankList(model.members, model.days)
		model.rankOf = {}
		for _, member in ipairs(model.members) do
			model.rankOf[member.full], model.rankOf[member.name] = member.rank, member.rank
		end
		model.timelineRanks = TimelineRanks(model)
	end
	return model
end

-- OUTILS D'AFFICHAGE ------------------------------------------------------------------------------

-- Éléments recyclés : Pool(création) → { Acquire(), Release() }.
local function Pool(create)
	local items, used = {}, 0
	return {
		Acquire = function()
			used = used + 1
			items[used] = items[used] or create()
			items[used]:Show()
			return items[used]
		end,
		Release = function()
			for _, item in ipairs(items) do
				item:Hide()
			end
			used = 0
		end,
	}
end

local function TextPool(parent, font)
	return Pool(function()
		local text = parent:CreateFontString(nil, "OVERLAY", Font(font))
		text:SetWordWrap(false)
		return text
	end)
end

local function DayLabel(day)
	local _, m, d = F.DayParts(day)
	return L["%s %d %s"]:format(H.WEEKDAYS[F.Weekday(day) + 1], d, H.MONTHS_IN_TEXT[m])
end

local function DateText(day)
	return date(L["%d/%m/%Y"], F.DayStart(day) + 43200)
end

-- CHRONIQUE ---------------------------------------------------------------------------------------

local function IsOpen(key)
	return not closed[key]
end

local function ChronicleItems()
	local items = {}
	local function AddDays(list, prefix)
		local i = 1
		while i <= #list do
			local day, count = list[i].day, 0
			while list[i + count] and list[i + count].day == day do
				count = count + 1
			end
			-- key : le numéro du jour y est lu par Liste.lua (caractères 9 et 10).
			local key = day .. prefix
			items[#items + 1] = { header = 3, key = key, label = DayLabel(day), count = count }
			if IsOpen(key) then
				for j = i, i + count - 1 do
					items[#items + 1] = list[j]
				end
			end
			i = i + count
		end
	end
	if #current.upcoming > 0 then
		items[1] = { header = 2, key = "avenir", label = L["À venir"], count = #current.upcoming }
		if IsOpen("avenir") then
			AddDays(current.upcoming, "+")
		end
	end
	-- Faits du plus récent au plus ancien, par mois.
	local months, order = {}, {}
	for i = #current.facts, 1, -1 do
		local fact = current.facts[i]
		local month = fact.day:sub(1, 7)
		if not months[month] then
			months[month] = {}
			order[#order + 1] = month
		end
		table.insert(months[month], fact)
	end
	table.sort(order, function(a, b)
		return a > b
	end)
	for _, month in ipairs(order) do
		local list = months[month]
		-- Un fait au jour seul (midi) reste dans son jour : l'ordre des heures suit celui des jours.
		table.sort(list, function(a, b)
			if a.day ~= b.day then
				return a.day > b.day
			elseif a.time ~= b.time then
				return a.time > b.time
			end
			return a.text < b.text
		end)
		items[#items + 1] = { header = 2, key = month, count = #list,
			label = H.MONTHS[tonumber(month:sub(6, 7))] .. " " .. month:sub(1, 4) }
		if IsOpen(month) then
			AddDays(list, "")
		end
	end
	return items
end

local function BuildChronicle(page)
	local motd = CreateFrame("Frame", nil, page)
	motd:SetPoint("TOPLEFT", 8, 0)
	motd:SetPoint("TOPRIGHT", -8, 0)
	motd:SetHeight(28)
	motd.text = motd:CreateFontString(nil, "OVERLAY", Font("GameFontHighlightSmall"))
	motd.text:SetAllPoints()
	motd.text:SetJustifyH("LEFT")
	motd.text:SetJustifyV("MIDDLE")
	motd.text:SetMaxLines(2)
	motd:EnableMouse(true)
	motd:SetScript("OnEnter", function(self)
		local entry = current and current.entry
		if entry and (entry.motd or "") ~= "" then
			GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
			GameTooltip:AddLine(L["Message du jour"])
			GameTooltip:AddLine(entry.motd, 1, 1, 1)
			if entry.motdAt then
				GameTooltip:AddLine(L["Vu la première fois le %s."]:format(DateText(ns.DayOf(entry.motdAt))), 0.7, 0.7, 0.7)
			end
			H.ShowTooltip()
		end
	end)
	motd:SetScript("OnLeave", GameTooltip_Hide)
	page.list = ns.BuildList(page, {
		onClick = function(item, button)
			if item.header and button == "LeftButton" then
				closed[item.key] = IsOpen(item.key) or nil
				Render()
			end
		end,
		tooltip = function(item)
			if item.header then
				return nil
			end
			local lines = { DayLabel(item.day) .. (item.timeText ~= "" and " · " .. item.timeText or ""), item.text }
			lines[3] = item.note
			return lines
		end,
		showTooltip = H.ShowTooltip,
		isOpen = IsOpen,
		eventText = function(item)
			return item.text
		end,
		setIcon = function(texture, item)
			H.SetIcon(texture, item.icon)
		end,
		countText = function(n)
			return L["%d événement(s)"]:format(n)
		end,
	}, 32)
	page.list.emptyText:SetText(L["Aucun événement de guilde relevé pour l'instant."])
	function page.Render()
		local text = current.entry.motd or ""
		motd.text:SetText(text ~= "" and "|cffffd100" .. L["Message du jour"] .. "|r · " .. text or "")
		page.list.SetItems(ChronicleItems())
	end
end

-- Clic sur la frise : le jour, déplié et amené en haut de la chronique.
local function OpenDay(fact)
	local key = fact.day
	if fact.kind == "calendrier" then
		key = key .. "+"
		closed.avenir = nil
	else
		closed[key:sub(1, 7)] = nil
	end
	closed[key] = nil
	currentTab = "chronique"
	pages.chronique.list.ScrollToKey(key)
	Render()
end

-- MEMBRES -----------------------------------------------------------------------------------------

-- Colonnes : largeur fixe (width) ou part de la place restante (flex).
local COLUMNS = {
	{ key = "name", label = L["Nom"], flex = 1.2 },
	{ key = "level", label = L["Niv."], width = 40 },
	{ key = "race", label = L["Race"], flex = 1 },
	{ key = "rank", label = L["Grade"], flex = 1 },
	{ key = "professions", label = L["Métiers"], flex = 1.6 },
}
if not H.IS_RETAIL then
	COLUMNS[#COLUMNS + 1] = { key = "lockpicking", label = L["Croch."], width = 50 }
	COLUMNS[#COLUMNS + 1] = { key = "legacy", label = L["Héritage"], width = 60 }
end

local function SortedMembers()
	local list = {}
	for i, member in ipairs(current.members) do
		list[i] = member
	end
	local field = sortKey == "rank" and "rankIndex" or sortKey
	table.sort(list, function(a, b)
		local va, vb = a[field], b[field]
		-- Valeur absente ou vide : toujours en bas.
		local emptyA, emptyB = va == nil or va == "", vb == nil or vb == ""
		if emptyA ~= emptyB then
			return emptyB
		end
		if not emptyA and va ~= vb then
			if sortDown then
				return va > vb
			end
			return va < vb
		end
		return a.full < b.full
	end)
	return list
end

local function LayoutColumns(width, fields)
	local flex, fixed = 0, 0
	for _, column in ipairs(COLUMNS) do
		flex, fixed = flex + (column.flex or 0), fixed + (column.width or 0)
	end
	local x, unit = 4, math.max(0, width - fixed - 8) / flex
	for i, column in ipairs(COLUMNS) do
		local w = column.width or column.flex * unit
		fields[i]:ClearAllPoints()
		fields[i]:SetPoint("LEFT", x, 0)
		fields[i]:SetWidth(math.max(1, w - 6))
		x = x + w
	end
end

local function MemberTooltip(row)
	local member = row.member
	GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
	GameTooltip:AddLine(ClassText(member.full, member.class))
	local class = LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[member.class] or member.class
	local function Line(label, value)
		if value and value ~= "" then
			GameTooltip:AddDoubleLine(label, tostring(value), 0.7, 0.7, 0.7, 1, 1, 1)
		end
	end
	Line(L["Niveau"], member.level)
	Line(L["Classe"], class)
	Line(L["Race"], member.race)
	Line(L["Grade"], member.rank)
	Line(L["Métiers"], member.professions)
	Line(L["Héritage"], member.legacy)
	if member.skills then
		GameTooltip:AddLine(" ")
		for _, skill in ipairs(member.skills) do
			GameTooltip:AddDoubleLine(skill.label, skill.value .. " / " .. skill.max, 1, 0.82, 0, 1, 1, 1)
		end
	end
	H.ShowTooltip()
end

local function BuildMembers(page)
	local header = CreateFrame("Frame", nil, page)
	header:SetPoint("TOPLEFT", 6, 0)
	header:SetPoint("TOPRIGHT", -20, 0)
	header:SetHeight(20)
	local titles = {}
	for i, column in ipairs(COLUMNS) do
		local title = CreateFrame("Button", nil, header)
		title:SetHeight(20)
		title.text = title:CreateFontString(nil, "OVERLAY", Font("GameFontNormalSmall"))
		title.text:SetAllPoints()
		title.text:SetJustifyH("LEFT")
		title.text:SetWordWrap(false)
		title:SetScript("OnClick", function()
			if sortKey == column.key then
				sortDown = not sortDown
			else
				-- Chiffres : du plus grand au plus petit d'abord ; textes et grades : l'inverse.
				sortKey = column.key
				sortDown = column.key == "level" or column.key == "lockpicking" or column.key == "legacy"
			end
			Render()
		end)
		title:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:AddLine(column.label)
			if column.key == "lockpicking" or column.key == "legacy" then
				GameTooltip:AddLine(L["Connu seulement pour vos personnages : le jeu ne le montre pas pour les autres membres."],
					1, 1, 1)
			end
			GameTooltip:AddLine(L["Clic : trier par cette colonne."], 1, 1, 1)
			H.ShowTooltip()
		end)
		title:SetScript("OnLeave", GameTooltip_Hide)
		titles[i] = title
	end

	local scrollBox = CreateFrame("Frame", nil, page, "WowScrollBoxList")
	scrollBox:SetPoint("TOPLEFT", 6, -22)
	scrollBox:SetPoint("BOTTOMRIGHT", -20, 6)
	local scrollBar = CreateFrame("EventFrame", nil, page, "MinimalScrollBar")
	scrollBar:SetPoint("TOPLEFT", scrollBox, "TOPRIGHT", 4, 0)
	scrollBar:SetPoint("BOTTOMLEFT", scrollBox, "BOTTOMRIGHT", 4, 0)
	local view = CreateScrollBoxListLinearView()
	view:SetElementExtent(18)
	view:SetElementInitializer("Button", function(row, member)
		if not row.fields then
			row.fields = {}
			for i in ipairs(COLUMNS) do
				local text = row:CreateFontString(nil, "OVERLAY", Font("GameFontHighlightSmall"))
				text:SetJustifyH("LEFT")
				text:SetWordWrap(false)
				row.fields[i] = text
			end
			local hover = row:CreateTexture(nil, "HIGHLIGHT")
			hover:SetAllPoints()
			hover:SetColorTexture(1, 1, 1, 0.08)
			row:SetScript("OnEnter", MemberTooltip)
			row:SetScript("OnLeave", GameTooltip_Hide)
		end
		row.member = member
		for i, column in ipairs(COLUMNS) do
			local value = member[column.key]
			row.fields[i]:SetText(column.key == "name" and ClassText(member.name, member.class)
				or value and tostring(value) or "")
		end
		LayoutColumns(scrollBox:GetWidth(), row.fields)
	end)
	ScrollUtil.InitScrollBoxListWithScrollBar(scrollBox, scrollBar, view)
	if P.SkinScrollBar then
		P.SkinScrollBar(scrollBar)
	end
	function page.Render()
		for i, column in ipairs(COLUMNS) do
			local mark = sortKey == column.key and (sortDown and " -" or " +") or ""
			titles[i].text:SetText(column.label .. mark)
		end
		LayoutColumns(scrollBox:GetWidth(), titles)
		scrollBox:SetDataProvider(CreateDataProvider(SortedMembers()), ScrollBoxConstants.RetainScrollPosition)
	end
end

-- FRISE -------------------------------------------------------------------------------------------

-- Une piste par type de fait (fact.lane), de haut en bas ; seules celles qui ont des faits sont montrées.
-- share : part de la hauteur ; draw : « updown » (up au-dessus du milieu, down en dessous),
-- « levels » (une courbe par personnage), sinon icônes ; count : nombre écrit pour un groupe.
local LANES = {
	{ key = "membre", label = L["Membres"], icon = ICONS.membre, share = 2, draw = "updown",
		up = L["%d arrivées"], down = L["%d départs"] },
	{ key = "niveau", label = L["Niveaux"], icon = ICONS.niveau, share = 2, draw = "levels", count = L["%d niveaux"] },
	{ key = "grade", label = L["Grades"], icon = ICONS.grade, share = 1.8, draw = "updown",
		up = L["%d promotions"], down = L["%d rétrogradations"] },
	{ key = "hautfait", label = L["Hauts faits"], icon = ICONS.hautfait, share = 1, count = L["%d hauts faits"] },
	{ key = "sortie", label = L["Sorties"], icon = ICONS.party, share = 1, count = L["%d sorties"] },
	{ key = "metier", label = L["Métiers"], icon = ICONS.metier, share = 1, count = L["%d métiers"] },
	{ key = "objet", label = L["Objets"], icon = ICONS.objet, share = 1, count = L["%d objets"] },
	{ key = "calendrier", label = L["Calendrier"], icon = ICONS.calendrier, share = 1, count = L["%d rendez-vous"] },
}

-- Colonnes d'une échelle : jours (Semaine, Mois), semaines du lundi (Tous), ou mois si les semaines
-- feraient moins de WEEK_MIN px ; nil en Jour. Colonne = { startKey, endKey }. En Tous, la période est
-- élargie à des colonnes entières.
local function Columns(scale, period, width)
	if scale == "jour" then
		return nil
	end
	local step, monthly = 1, false
	if scale == "tous" then
		step = 7
		local first = F.Period("semaine", period.startKey).startKey
		local weeks = (F.DayStart(period.endKey) - F.DayStart(first)) / (7 * 86400)
		monthly = width / math.max(1, weeks) < WEEK_MIN
		period.startKey = monthly and period.startKey:sub(1, 7) .. "-01" or first
	end
	local columns, day = {}, period.startKey
	while day < period.endKey do
		local nextKey = monthly and F.Period("mois", day).endKey or F.AddDays(day, step)
		columns[#columns + 1] = { startKey = day, endKey = nextKey }
		day = nextKey
	end
	period.endKey = day
	period.start, period.stop = F.DayStart(period.startKey), F.DayStart(day)
	return columns, monthly
end

-- Groupes de faits, déjà triés par x : par colonne (item.column), sinon par faits voisins à moins de
-- CLUSTER_PX (Jour). Groupe = { x, items, main (le plus lourd), column, day (si un seul), count (format) }.
local function Clusters(items, count)
	local clusters = {}
	for _, item in ipairs(items) do
		local last, fact = clusters[#clusters], item.fact
		local same
		if last and item.column then
			same = last.column == item.column
		elseif last then
			same = item.x - last.first <= CLUSTER_PX
		end
		if same then
			last.items[#last.items + 1] = item
			last.sum = last.sum + item.x
			last.day = last.day == fact.day and last.day or nil
			if fact.weight > last.main.weight then
				last.main = fact
			end
		else
			clusters[#clusters + 1] = { first = item.x, sum = item.x, items = { item }, main = fact, day = fact.day,
				column = item.column, count = count }
		end
	end
	for _, cluster in ipairs(clusters) do
		cluster.x = cluster.column and cluster.column.x + cluster.column.w / 2 or cluster.sum / #cluster.items
	end
	return clusters
end

-- Lignes de texte d'un groupe, au plus max : qui et quoi pour un fait seul ; sinon le nombre puis les
-- noms (ou lieux) distincts, « et n de plus » s'ils ne tiennent pas.
local function ClusterLines(cluster, max)
	local lines = {}
	if #cluster.items == 1 then
		lines[1], lines[2] = cluster.main.title, cluster.main.short
	else
		lines[1] = cluster.count:format(#cluster.items)
		local seen = {}
		for _, item in ipairs(cluster.items) do
			local title = item.fact.title
			if not seen[title] then
				seen[title] = true
				lines[#lines + 1] = title
			end
		end
	end
	if #lines > max then
		local hidden = #lines - max + 1
		for i = #lines, max + 1, -1 do
			lines[i] = nil
		end
		if max >= 3 then
			lines[max] = L["et %d de plus"]:format(hidden)
		end
	end
	return lines
end

-- Courbes de niveau : { { name, color, points = { { x, level, items } } } }, un point par fait, un seul
-- par colonne en Tous. Départ : niveau d'avant le premier fait, au début de son jour.
local function LevelCurves(items, startX, merge)
	local curves, byName = {}, {}
	for _, item in ipairs(items) do
		local fact = item.fact
		local curve = byName[fact.title]
		if not curve then
			local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[fact.class or ""]
			curve = { name = fact.title, color = color and { color.r, color.g, color.b } or GOLD,
				points = { { x = startX(fact), level = fact.from } } }
			byName[fact.title] = curve
			curves[#curves + 1] = curve
		end
		local last = curve.points[#curve.points]
		if merge and last.items and last.column == item.column then
			last.x, last.level = item.x, math.max(last.level, fact.level)
			last.items[#last.items + 1] = item
		else
			curve.points[#curve.points + 1] = { x = item.x, level = fact.level, column = item.column, items = { item } }
		end
	end
	table.sort(curves, function(a, b)
		local la, lb = a.points[#a.points].level, b.points[#b.points].level
		if la ~= lb then
			return la > lb
		end
		return a.name < b.name
	end)
	return curves
end

-- Pastilles des grades à cocher (frise, graphiques) : fonction(grades, gauche, haut, largeur) qui les pose
-- à la suite, sur autant de rangs qu'il faut, et renvoie le bas.
local function RankChips(parent)
	local chips = Pool(function()
		return H.CreateChip(parent, ICONS.membre, function(self)
			offRanks[self.rank.name] = not offRanks[self.rank.name] or nil
			Render()
		end, function(self)
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:AddLine(self.label:GetText())
			if self.rank.former then
				GameTooltip:AddLine(L["Coché : la frise montre aussi les personnes qui ne sont plus dans la guilde."], 1, 1, 1)
			else
				GameTooltip:AddLine(L["Coché : les membres de ce grade comptent dans la frise et les graphiques."], 1, 1, 1)
			end
			if self.rank.old then
				GameTooltip:AddLine(L["Grade d'autrefois : plus aucun membre aujourd'hui."], 0.7, 0.7, 0.7)
			end
			H.ShowTooltip()
		end)
	end)
	return function(ranks, left, top, width)
		chips.Release()
		local x, y = 0, 0
		for _, rank in ipairs(ranks) do
			local chip = chips.Acquire()
			chip.rank = rank
			chip.label:SetText(rank.label or rank.name ~= "" and rank.name or "?")
			local w = math.min(width, math.ceil(chip.label:GetStringWidth()) + 28)
			if x > 0 and x + w > width then
				x, y = 0, y + 24
			end
			chip:SetWidth(w)
			chip:ClearAllPoints()
			chip:SetPoint("TOPLEFT", left + x, -(top + y))
			H.PaintChip(chip, not offRanks[rank.name], offRanks[rank.name])
			x = x + w + 4
		end
		return top + y + (#ranks > 0 and 20 or 0)
	end
end

local function BuildTimeline(page)
	local periodText
	local scaleButtons = {}
	local function Shift(step)
		friseState.anchor = F.ShiftAnchor(friseState.scale, friseState.anchor, step)
		Render()
	end
	local prev = H.MakeButton(page, "<", 24, function()
		Shift(-1)
	end, L["Période précédente (jour, semaine ou mois selon l'échelle)."])
	prev:SetPoint("TOPLEFT", 6, 0)
	local previous
	for i = #F.SCALES, 1, -1 do
		local scale = F.SCALES[i]
		local button = H.MakeButton(page, scale.label, scale.key == "semaine" and 62 or 46, function()
			friseState.scale = scale.key
			Render()
		end, L["Échelle de la frise : un jour, une semaine, un mois ou toutes les dates connues."])
		button.scale = scale.key
		if previous then
			button:SetPoint("RIGHT", previous, "LEFT", -2, 0)
		else
			button:SetPoint("TOPRIGHT", -6, 0)
		end
		scaleButtons[#scaleButtons + 1] = button
		previous = button
	end
	local nextButton = H.MakeButton(page, ">", 24, function()
		Shift(1)
	end, L["Période suivante."])
	nextButton:SetPoint("RIGHT", previous, "LEFT", -8, 0)
	periodText = page:CreateFontString(nil, "OVERLAY", Font("GameFontNormal"))
	periodText:SetPoint("LEFT", prev, "RIGHT", 6, 0)
	periodText:SetPoint("RIGHT", nextButton, "LEFT", -6, 0)
	periodText:SetWordWrap(false)

	local area = CreateFrame("Frame", nil, page)
	area:SetPoint("TOPLEFT", 10, -26)
	area:SetPoint("BOTTOMRIGHT", -10, 6)
	area:SetClipsChildren(true)
	local PlaceRanks = RankChips(page)
	local none = area:CreateFontString(nil, "OVERLAY", Font("GameFontDisable"))
	none:SetPoint("CENTER")
	none:SetText(L["Rien de noté pour la guilde sur cette période."])

	-- Traits, teintes des jours et des pistes (couche et couleur posées à chaque dessin).
	local rects = Pool(function()
		return area:CreateTexture(nil, "BACKGROUND")
	end)
	local segments = Pool(function()
		return H.CreateSmoothLine(area)
	end)
	local levelDots = Pool(function()
		return H.CreateDot(area, 8)
	end)
	local tickTexts = TextPool(area, "GameFontDisableSmall")
	local texts, dimTexts = TextPool(area, "GameFontHighlightSmall"), TextPool(area, "GameFontDisableSmall")
	local laneNames = Pool(function()
		local text = area:CreateFontString(nil, "OVERLAY", Font("GameFontNormalSmall"))
		text:SetJustifyH("LEFT")
		text:SetWordWrap(false)
		return text
	end)
	local laneIcons = Pool(function()
		local icon = area:CreateTexture(nil, "ARTWORK")
		icon:SetSize(LANE_ICON, LANE_ICON)
		icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		return icon
	end)
	local sample = area:CreateFontString(nil, "OVERLAY", Font("GameFontHighlightSmall")) -- hauteur d'une ligne
	sample:SetAlpha(0)
	sample:SetPoint("TOPLEFT")
	-- Dates, sous les pistes : un clic ouvre le jour, la semaine ou le mois ; toute la colonne s'éclaire.
	local function Hint(button, text)
		button:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT", self:GetWidth())
			GameTooltip:AddLine(type(text) == "function" and text() or text, 1, 1, 1)
			H.ShowTooltip()
		end)
		button:SetScript("OnLeave", GameTooltip_Hide)
	end
	local zones = Pool(function()
		local zone = CreateFrame("Button", nil, area)
		zone:SetFrameLevel(area:GetFrameLevel() + 1)
		zone.hover = zone:CreateTexture(nil, "HIGHLIGHT")
		zone.hover:SetPoint("BOTTOMLEFT")
		zone.hover:SetPoint("BOTTOMRIGHT")
		zone.hover:SetColorTexture(1, 1, 1, 0.07)
		zone:SetScript("OnClick", function(self)
			friseState.anchor = self.day
			friseState.scale = self.scale
			Render()
		end)
		Hint(zone, L["Clic : agrandir ces dates."])
		return zone
	end)
	-- Pistes : un clic agrandit la piste à toute la hauteur, un autre les remet toutes. Infobulle sur le
	-- nom seulement (laneTitles), pour ne pas gêner la lecture de la piste.
	local function ToggleLane(self)
		friseState.lane = friseState.lane ~= self.lane and self.lane or nil
		GameTooltip:Hide()
		Render()
	end
	local laneRows = Pool(function()
		local row = CreateFrame("Button", nil, area)
		row:SetFrameLevel(area:GetFrameLevel() + 1)
		local hover = row:CreateTexture(nil, "HIGHLIGHT")
		hover:SetAllPoints()
		hover:SetColorTexture(1, 1, 1, 0.04)
		row:SetScript("OnClick", ToggleLane)
		return row
	end)
	local laneTitles = Pool(function()
		local title = CreateFrame("Button", nil, area)
		title:SetFrameLevel(area:GetFrameLevel() + 2)
		local hover = title:CreateTexture(nil, "HIGHLIGHT")
		hover:SetAllPoints()
		hover:SetColorTexture(1, 1, 1, 0.06)
		title:SetScript("OnClick", ToggleLane)
		Hint(title, function()
			return friseState.lane and L["Clic : revenir à toutes les lignes."] or L["Clic : agrandir cette ligne."]
		end)
		return title
	end)
	-- Survol et clic d'un élément qui montre un groupe (button.cluster).
	local function Interactive(button)
		button:SetScript("OnEnter", function(self)
			local items = self.cluster.items
			GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
			local day = self.cluster.day -- nil : groupe sur plusieurs jours
			local title = #items > 1 and self.cluster.count:format(#items) or nil
			GameTooltip:AddLine(title and day and title .. " · " .. DayLabel(day) or title or DayLabel(day))
			for i = 1, math.min(#items, TOOLTIP_MAX) do
				local fact = items[i].fact
				local when = (not day and F.DayShort(fact.day) .. " " or "") .. fact.timeText
				GameTooltip:AddLine((when ~= "" and "|cff999999" .. when .. "|r  " or "") .. fact.text, 1, 1, 1)
			end
			if #items > TOOLTIP_MAX then
				GameTooltip:AddLine(L["et %d de plus"]:format(#items - TOOLTIP_MAX), 0.7, 0.7, 0.7)
			end
			GameTooltip:AddLine(L["Clic : ce jour dans la chronique."], 0.7, 0.7, 0.7)
			H.ShowTooltip()
		end)
		button:SetScript("OnLeave", GameTooltip_Hide)
		button:SetScript("OnClick", function(self)
			OpenDay(self.cluster.main)
		end)
	end
	-- Surfaces sensibles des points des courbes.
	local hits = Pool(function()
		local hit = CreateFrame("Button", nil, area)
		hit:SetFrameLevel(area:GetFrameLevel() + 4)
		local hover = hit:CreateTexture(nil, "HIGHLIGHT")
		hover:SetAllPoints()
		hover:SetColorTexture(1, 1, 1, 0.08)
		Interactive(hit)
		return hit
	end)
	local markers = Pool(function()
		local marker = CreateFrame("Button", nil, area)
		marker:SetFrameLevel(area:GetFrameLevel() + 4)
		marker:SetSize(ICON, ICON)
		marker.border = marker:CreateTexture(nil, "BACKGROUND")
		marker.border:SetPoint("TOPLEFT", -1, 1)
		marker.border:SetPoint("BOTTOMRIGHT", 1, -1)
		marker.border:SetColorTexture(0, 0, 0, 0.9)
		marker.icon = marker:CreateTexture(nil, "ARTWORK")
		marker.icon:SetAllPoints()
		marker.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		marker.badge = marker:CreateFontString(nil, "OVERLAY", Font("GameFontNormalSmall"))
		marker.badge:SetPoint("TOPRIGHT", 5, 4)
		marker:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
		Interactive(marker)
		return marker
	end)

	-- Dessin de la frise. La taille de la zone n'est juste qu'une image après l'affichage de la page
	-- (elle vaut zéro ou l'ancienne avant) : toujours appelé par page.Render, jamais directement.
	-- Positions en px depuis le coin haut gauche de la zone, y vers le bas.
	local function Rect(x, y, w, h, layer, r, g, b, a)
		local rect = rects.Acquire()
		rect:SetDrawLayer("BACKGROUND", layer)
		rect:SetColorTexture(r, g, b, a)
		rect:ClearAllPoints()
		rect:SetPoint("TOPLEFT", x, -y)
		rect:SetSize(math.max(1, w), math.max(1, h))
	end
	local function Segment(x1, y1, x2, y2, thickness, color, alpha)
		local line = segments.Acquire()
		line:SetThickness(thickness * 2) -- la moitié de la texture (H.CreateSmoothLine)
		line:SetVertexColor(color[1], color[2], color[3], alpha or 1)
		line:SetStartPoint("TOPLEFT", area, x1, -y1)
		line:SetEndPoint("TOPLEFT", area, x2, -y2)
	end
	local function Dot(x, y, size, layer, color)
		local dot = levelDots.Acquire()
		dot:SetDrawLayer("ARTWORK", layer)
		dot:SetVertexColor(color[1], color[2], color[3], 1)
		dot:SetSize(size, size)
		dot:ClearAllPoints()
		dot:SetPoint("CENTER", area, "TOPLEFT", x, -y)
	end
	-- Texte calé à gauche (x : bord gauche) ou centré (x : milieu) ; width nil : largeur naturelle.
	local function Text(pool, text, x, y, width, justify)
		local label = pool.Acquire()
		label:SetWidth(width or 0)
		label:SetText(text)
		label:SetJustifyH(justify)
		label:ClearAllPoints()
		label:SetPoint(justify == "CENTER" and "TOP" or "TOPLEFT", area, "TOPLEFT", x, -y)
		return label
	end
	local function Hit(cluster, x, y, w, h)
		local hit = hits.Acquire()
		hit.cluster = cluster
		hit:ClearAllPoints()
		hit:SetPoint("TOPLEFT", area, "TOPLEFT", x, -y)
		hit:SetSize(math.max(1, w), math.max(1, h))
	end

	-- Une icône par groupe, toutes à la même hauteur ; dessous, ses lignes de texte, ou le nombre si la
	-- colonne est étroite. color : liseré de couleur (arrivées, départs) et icône de la piste.
	local function DrawIcons(lane, items, top, height, lineH, left, right, count, color)
		if #items == 0 then
			return
		end
		local columnW = items[1].column and items[1].column.w
		for _, item in ipairs(items) do
			columnW = columnW and math.min(columnW, item.column.w)
		end
		local edge = color and 2 or 1
		local icon = height >= BIG_ICON + 2 * lineH + 12 and BIG_ICON or ICON
		icon = math.max(8, math.min(icon, height - 4 - 2 * edge, columnW and columnW - 2 * edge - 1 or icon))
		local labelW = math.floor(columnW and columnW - 6 or LABEL_PX - 6)
		local max = math.max(0, math.floor((height - icon - 5 - 2 * edge) / lineH))
		if friseState.lane ~= lane.key then
			max = math.min(5, max)
		end
		local clusters, lastRight, most = Clusters(items, count), -math.huge, 0
		for _, cluster in ipairs(clusters) do
			cluster.iconX = math.max(left + icon / 2 + edge, math.min(right - icon / 2 - edge, cluster.x))
			cluster.labelX = math.max(left + labelW / 2 + 2, math.min(right - labelW / 2 - 2, cluster.iconX))
			cluster.lines = {}
			if labelW >= LABEL_MIN and max > 0 and cluster.labelX - labelW / 2 >= lastRight + 4 then
				cluster.lines = ClusterLines(cluster, max)
				lastRight = cluster.labelX + labelW / 2
			end
			cluster.below = #cluster.lines == 0 and #cluster.items > 1 and max > 0
			most = math.max(most, #cluster.lines, cluster.below and 1 or 0)
		end
		local y = top + math.max(1 + edge, (height - icon - 2 * edge - most * lineH) / 2)
		for _, cluster in ipairs(clusters) do
			local marker = markers.Acquire()
			marker.cluster = cluster
			marker:SetSize(icon, icon)
			marker:ClearAllPoints()
			marker:SetPoint("TOP", area, "TOPLEFT", cluster.iconX, -y)
			marker.border:ClearAllPoints()
			marker.border:SetPoint("TOPLEFT", -edge, edge)
			marker.border:SetPoint("BOTTOMRIGHT", edge, -edge)
			if color then
				marker.border:SetColorTexture(color[1], color[2], color[3], 1)
			else
				marker.border:SetColorTexture(0, 0, 0, 0.9)
			end
			H.SetIcon(marker.icon, color and lane.icon or cluster.main.icon)
			local many = #cluster.items > 1
			marker.badge:SetText(many and #cluster.lines == 0 and not cluster.below and icon >= 14 and #cluster.items or "")
			local textY = y + icon + edge + 1
			if cluster.below then
				Text(texts, #cluster.items, cluster.iconX, textY, nil, "CENTER")
			end
			for n, line in ipairs(cluster.lines) do
				Text(n == 1 and texts or dimTexts, line, cluster.labelX, textY + (n - 1) * lineH, labelW, "CENTER")
			end
		end
	end

	-- Deux moitiés : au-dessus du milieu, liseré vert (arrivées, promotions) ; en dessous, rouge.
	local function DrawUpDown(lane, items, top, height, lineH, left, right)
		local up, down = {}, {}
		for _, item in ipairs(items) do
			table.insert(item.fact.up and up or down, item)
		end
		Rect(left, top + height / 2, right - left, 1, 3, 1, 1, 1, 0.1)
		DrawIcons(lane, up, top, height / 2, lineH, left, right, lane.up, GREEN)
		DrawIcons(lane, down, top + height / 2, height / 2, lineH, left, right, lane.down, RED)
	end

	-- Une courbe par personnage, à la couleur de sa classe. Piste ordinaire : nom et niveau au bout, là où
	-- ils ne couvrent ni une courbe ni un autre nom. Piste agrandie : tous les noms dans une colonne à
	-- droite (de right à width), reliés à leur courbe, graduations et niveau de chaque point.
	local function DrawLevels(lane, items, top, height, lineH, left, right, width, X, merge)
		if #items == 0 then
			return
		end
		local zoomed = friseState.lane == lane.key
		local curves = LevelCurves(items, function(fact)
			return X(F.DayStart(fact.day))
		end, merge)
		local low, high = math.huge, -math.huge
		for _, curve in ipairs(curves) do
			for _, point in ipairs(curve.points) do
				low, high = math.min(low, point.level), math.max(high, point.level)
			end
		end
		if high - low < 4 then -- une seule montée ne remplit pas toute la piste
			low, high = math.max(1, low - 2), high + 2
		end
		local margin = zoomed and lineH + 8 or math.min(12, height / 5)
		local perLevel = (height - 2 * margin) / (high - low)
		local function Y(level)
			return top + height - margin - (level - low) * perLevel
		end
		-- Repères de niveau : tous les 1, 2, 5, 10... (agrandie), sinon en haut et en bas de la piste.
		local marks = { low, high }
		if zoomed then
			local step = 20
			for _, candidate in ipairs({ 1, 2, 5, 10 }) do
				if candidate * perLevel >= 2.5 * lineH then
					step = candidate
					break
				end
			end
			marks = {}
			for level = math.ceil(low / step) * step, high, step do
				marks[#marks + 1] = level
			end
		end
		for _, level in ipairs(marks) do
			Rect(left, Y(level), right - left, 1, 3, 1, 1, 1, 0.07)
			if zoomed or height >= 4 * lineH then
				Text(dimTexts, level, left + 3, Y(level) - ((zoomed or level == low) and lineH or -2), nil, "LEFT")
			end
		end
		-- busy : points relevés le long des courbes, que les noms évitent.
		local points, busy = {}, {}
		for _, curve in ipairs(curves) do
			local previous
			for _, point in ipairs(curve.points) do
				local y = Y(point.level)
				if previous then
					Segment(previous.x, previous.y, point.x, y, 2, curve.color, 0.9)
					local steps = math.max(1, math.ceil(math.abs(point.x - previous.x) / 8))
					for i = 0, steps do
						busy[#busy + 1] = { x = previous.x + (point.x - previous.x) * i / steps,
							y = previous.y + (y - previous.y) * i / steps }
					end
				end
				previous = { x = point.x, y = y }
				if point.items then
					points[#points + 1] = { x = point.x, y = y, level = point.level, items = point.items, color = curve.color }
				end
			end
		end
		local placed = {}
		local function Free(x, y, w)
			if y < top + 1 or y + lineH > top + height - 1 then
				return false
			end
			for _, box in ipairs(placed) do
				if x < box.x + box.w and x + w > box.x and y < box.y + lineH and y + lineH > box.y then
					return false
				end
			end
			for _, point in ipairs(not zoomed and busy or {}) do
				if point.x > x - 4 and point.x < x + w + 4 and point.y > y - 1 and point.y < y + lineH + 1 then
					return false
				end
			end
			return true
		end
		if zoomed then
			-- Noms du plus haut niveau au plus bas, écartés pour ne pas se toucher.
			local shown = math.min(#curves, math.max(1, math.floor((height - 4) / lineH)))
			if shown < #curves then
				shown = math.max(1, shown - 1)
			end
			local rows = shown + (shown < #curves and 1 or 0)
			local spots, y = {}, top + 2
			for i = 1, shown do
				local path = curves[i].points
				y = math.max(y, Y(path[#path].level) - lineH / 2)
				spots[i] = y
				y = y + lineH
			end
			local limit = top + height - 2 - (rows - shown) * lineH
			for i = shown, 1, -1 do
				limit = math.min(limit - lineH, spots[i])
				spots[i] = limit
			end
			for i = 1, shown do
				local curve = curves[i]
				local last = curve.points[#curve.points]
				Segment(last.x, Y(last.level), right + 8, spots[i] + lineH / 2, 1, curve.color, 0.3)
				Text(texts, curve.name .. " " .. last.level, right + 11, spots[i], width - right - 12, "LEFT")
			end
			if rows > shown then
				Text(dimTexts, L["et %d de plus"]:format(#curves - shown), right + 11, top + height - 2 - lineH,
					width - right - 12, "LEFT")
			end
			for _, point in ipairs(points) do
				if Free(point.x - 9, point.y - 5 - lineH, 18) then
					placed[#placed + 1] = { x = point.x - 9, y = point.y - 5 - lineH, w = 18 }
					Text(dimTexts, point.level, point.x, point.y - 5 - lineH, nil, "CENTER")
				end
			end
		else
			for _, curve in ipairs(curves) do
				local last = curve.points[#curve.points]
				local label = Text(texts, curve.name .. " " .. last.level, 0, 0, nil, "LEFT")
				local w = math.min(label:GetStringWidth() + 4, 170)
				local found, x
				for _, try in ipairs({ last.x + 9, last.x - 9 - w }) do
					if not found and try >= left and try + w <= right then
						for _, offset in ipairs({ 0, -0.7, 0.7 }) do
							local y = Y(last.level) - lineH / 2 + offset * lineH
							if Free(try, y, w) then
								found, x = y, try
								break
							end
						end
					end
				end
				if found then
					placed[#placed + 1] = { x = x, y = found, w = w }
					label:SetWidth(w)
					label:ClearAllPoints()
					label:SetPoint("TOPLEFT", area, "TOPLEFT", x, -found)
				else
					label:Hide() -- pas de place : le nom est au survol des points et dans la piste agrandie
				end
			end
		end
		-- Points ; l'infobulle d'un point donne aussi ceux qui le touchent (équipe qui monte ensemble).
		for _, point in ipairs(points) do
			Dot(point.x, point.y, 9, 1, DARK)
			Dot(point.x, point.y, 6, 2, point.color)
			local near = {}
			for _, other in ipairs(points) do
				if math.abs(other.x - point.x) <= 7 and math.abs(other.y - point.y) <= 7 then
					for _, item in ipairs(other.items) do
						near[#near + 1] = item
					end
				end
			end
			local cluster = { items = near, main = point.items[#point.items].fact, day = near[1].fact.day, count = lane.count }
			for _, item in ipairs(near) do
				if item.fact.day ~= cluster.day then
					cluster.day = nil
				end
			end
			Hit(cluster, point.x - 7, point.y - 7, 14, 14)
		end
	end

	local function Draw()
		for _, pool in ipairs({ rects, segments, levelDots, tickTexts, texts, dimTexts, laneIcons, laneNames, zones, laneRows,
			laneTitles, hits, markers }) do
			pool.Release()
		end
		local scale = friseState.scale
		local width, height = area:GetSize()
		local all, days = {}, {}
		for _, list in ipairs({ current.facts, current.upcoming }) do
			for _, fact in ipairs(list) do
				if fact.lane then
					days[#days + 1] = fact.day -- période « Tous » : la même quels que soient les grades cochés
					if FactShown(fact) then
						all[#all + 1] = fact
					end
				end
			end
		end
		table.sort(days)
		local today = ns.DayOf(GetServerTime())
		friseState.anchor = friseState.anchor or today
		local period = F.Period(scale, friseState.anchor, days)
		periodText:SetText(F.PeriodLabel(scale, period))
		for _, button in ipairs(scaleButtons) do
			if button.scale == scale then
				button:LockHighlight()
			else
				button:UnlockHighlight()
			end
		end
		prev:SetEnabled(scale ~= "tous")
		nextButton:SetEnabled(scale ~= "tous")

		-- Pistes qui ont des faits sur la période.
		local byLane, lanes, shares = {}, {}, 0
		for _, fact in ipairs(all) do
			if fact.day >= period.startKey and fact.day < period.endKey then
				byLane[fact.lane] = byLane[fact.lane] or {}
				table.insert(byLane[fact.lane], { fact = fact })
			end
		end
		for _, lane in ipairs(LANES) do
			if friseState.lane == lane.key then -- agrandie : seule, même vide sur cette période
				byLane[lane.key] = byLane[lane.key] or {}
				lanes, shares = { lane }, lane.share
				break
			elseif not friseState.lane and byLane[lane.key] then
				lanes[#lanes + 1] = lane
				shares = shares + lane.share
			end
		end
		none:SetShown(#lanes == 0 or (friseState.lane and #byLane[friseState.lane] == 0) or false)

		-- Colonne des noms : à la mesure du plus long, au plus NAMES_MAX de la largeur.
		local left = 0
		local names = {}
		for i, lane in ipairs(lanes) do
			local text = laneNames.Acquire()
			text:SetWidth(0)
			text:SetText(lane.label)
			names[i] = text
			left = math.max(left, math.ceil(text:GetStringWidth()) + LANE_ICON + 14)
		end
		if friseState.lane then
			sample:SetText(L["Tout afficher"])
			left = math.max(left, math.ceil(sample:GetStringWidth()) + LANE_ICON + 14)
		end
		left = math.min(left, math.floor(width * NAMES_MAX))
		-- Niveaux agrandis : colonne des personnages à droite.
		local right = width
		if friseState.lane == "niveau" and #byLane.niveau > 0 then
			local widest = 0
			for _, item in ipairs(byLane.niveau) do
				sample:SetText(item.fact.title .. " " .. item.fact.level)
				widest = math.max(widest, sample:GetStringWidth())
			end
			right = width - math.min(math.ceil(widest) + 16, math.floor(width * 0.3))
		end

		local columns, monthly = Columns(scale, period, right - left)
		local span = math.max(1, period.stop - period.start)
		local function X(time)
			return left + math.max(0, math.min(1, (time - period.start) / span)) * (right - left)
		end
		local bottom = height - AXIS_H
		local lastLabel = -math.huge
		local function Tick(x, labelX, label)
			Rect(x, 0, 1, bottom, 2, 1, 1, 1, 0.08)
			if label then
				local text = tickTexts.Acquire()
				text:SetText(label)
				local half = text:GetStringWidth() / 2
				labelX = math.max(left + half, math.min(right - half, labelX))
				if labelX - half < lastLabel + 6 then
					text:Hide() -- toucherait la précédente
				else
					text:ClearAllPoints()
					text:SetPoint("BOTTOM", area, "BOTTOMLEFT", labelX, 2)
					lastLabel = labelX + half
				end
			end
		end
		if not columns then
			for hour = 0, 23 do
				local x = X(period.start + hour * 3600)
				Tick(x, x, hour % 3 == 0 and L["%d h"]:format(hour) or nil)
			end
			if period.startKey == today then
				Rect(X(GetServerTime()), 0, 1, bottom, 3, GOLD[1], GOLD[2], GOLD[3], 0.6) -- maintenant
			end
		end
		for _, column in ipairs(columns or {}) do
			local day = column.startKey
			column.x = X(F.DayStart(day))
			column.w = X(F.DayStart(column.endKey)) - column.x
			local _, m, d = F.DayParts(day)
			local label
			if monthly then
				label = H.MONTHS[m]
			elseif scale ~= "mois" then
				label = F.DayShort(day)
			elseif column.w >= 24 or d == 1 or d % 5 == 0 then
				label = tostring(d)
			end
			Tick(column.x, column.x + column.w / 2, label)
			local weekday = F.Weekday(day)
			if today >= day and today < column.endKey then
				Rect(column.x, 0, column.w, bottom, 1, GOLD[1], GOLD[2], GOLD[3], 0.13)
			elseif scale ~= "tous" and (weekday == 0 or weekday == 6) then
				Rect(column.x, 0, column.w, bottom, 1, GOLD[1], GOLD[2], GOLD[3], 0.05)
			end
			local zone = zones.Acquire()
			zone.day = day
			zone.scale = monthly and "mois" or scale == "semaine" and "jour" or "semaine"
			zone:ClearAllPoints()
			zone:SetPoint("TOPLEFT", column.x, -bottom)
			zone:SetPoint("BOTTOMRIGHT", area, "BOTTOMLEFT", column.x + math.max(1, column.w), 0)
			zone.hover:SetHeight(height)
		end

		-- Les pistes se partagent la hauteur, selon leur part.
		sample:SetText("Ag")
		local lineH = math.ceil(sample:GetStringHeight()) + 1
		local top = 0
		for i, lane in ipairs(lanes) do
			local laneH = bottom * lane.share / shares
			if i % 2 == 0 then
				Rect(0, top, width, laneH, 0, 1, 1, 1, 0.025)
			end
			Rect(0, top + laneH - 1, width, 1, 2, 0.62, 0.47, 0.25, i == #lanes and 0.9 or 0.3)
			local laneIcon = laneIcons.Acquire()
			H.SetIcon(laneIcon, lane.icon)
			laneIcon:ClearAllPoints()
			laneIcon:SetPoint("LEFT", area, "TOPLEFT", 2, -(top + laneH / 2))
			names[i]:ClearAllPoints()
			names[i]:SetPoint("LEFT", laneIcon, "RIGHT", 5, 0)
			names[i]:SetWidth(math.max(1, left - LANE_ICON - 11))
			if friseState.lane then
				Text(dimTexts, L["Tout afficher"], LANE_ICON + 7, top + laneH / 2 + lineH / 2 + 2, left - LANE_ICON - 11, "LEFT")
			end
			for pool, w in pairs({ [laneRows] = width, [laneTitles] = left }) do
				local button = pool.Acquire()
				button.lane = lane.key
				button:ClearAllPoints()
				button:SetPoint("TOPLEFT", area, "TOPLEFT", 0, -top)
				button:SetSize(w, laneH)
			end

			local items = byLane[lane.key]
			for _, item in ipairs(items) do
				local fact = item.fact
				item.x = X(fact.stamp and fact.time or F.DayStart(fact.day) + 43200)
				for _, column in ipairs(columns or {}) do
					if fact.day >= column.startKey and fact.day < column.endKey then
						item.column = column
						break
					end
				end
			end
			table.sort(items, function(a, b)
				if a.fact.day ~= b.fact.day then
					return a.fact.day < b.fact.day
				elseif a.x ~= b.x then
					return a.x < b.x
				end
				return a.fact.text < b.fact.text
			end)
			if lane.draw == "updown" then
				DrawUpDown(lane, items, top, laneH, lineH, left, right)
			elseif lane.draw == "levels" then
				DrawLevels(lane, items, top, laneH, lineH, left, right, width, X, scale == "tous")
			else
				DrawIcons(lane, items, top, laneH, lineH, left, right, lane.count)
			end
			top = top + laneH
		end
	end

	local pending
	function page.Render()
		if pending then
			return
		end
		pending = true
		C_Timer.After(0, function()
			pending = nil
			if page:IsVisible() and current and current.entry and area:GetWidth() > 1 then
				-- Grades sous la barre des échelles (un seul : rien à filtrer) ; la frise prend la suite.
				local ranks = #current.timelineRanks > 1 and current.timelineRanks or {}
				area:SetPoint("TOPLEFT", 10, -(PlaceRanks(ranks, 10, 26, page:GetWidth() - 20) + (#ranks > 0 and 4 or 0)))
				Draw()
			end
		end)
	end
	area:SetScript("OnSizeChanged", page.Render)
end

-- GRAPHIQUES --------------------------------------------------------------------------------------

local CHART_H, AXIS_W, BAR_H = 130, 36, 17

-- Points de la courbe (grades cochés) : { day, average, count } ; au plus un pour 4 px de large.
local function CurvePoints(width)
	local points = {}
	for _, day in ipairs(current.days) do
		local sum, count = 0, 0
		for rank, totals in pairs(day.ranks) do
			if not offRanks[rank] then
				sum, count = sum + totals[1], count + totals[2]
			end
		end
		if count > 0 then
			points[#points + 1] = { day = day.day, time = F.DayStart(day.day), average = sum / count, count = count }
		end
	end
	local step = math.ceil(#points / math.max(2, width / 4))
	if step > 1 then
		local kept = {}
		for i = 1, #points do
			if (#points - i) % step == 0 or i == 1 then
				kept[#kept + 1] = points[i]
			end
		end
		points = kept
	end
	return points
end

-- Niveau moyen de chaque grade coché, jour par jour : { { rank, color, points = { { day, time, v, count } } } },
-- et les jours gardés (au plus un pour 4 px de large).
local function RankCurves(width)
	local days = {}
	local step = math.max(1, math.ceil(#current.days / math.max(2, width / 4)))
	for i, day in ipairs(current.days) do
		if (#current.days - i) % step == 0 or i == 1 then
			days[#days + 1] = day
		end
	end
	local curves, used = {}, {}
	for index, rank in ipairs(current.ranks) do
		if not offRanks[rank.name] then
			local curve = { rank = rank, color = RANK_COLORS[(index - 1) % #RANK_COLORS + 1], points = {} }
			for _, day in ipairs(days) do
				local totals = day.ranks[rank.name]
				if totals and totals[2] > 0 then
					used[day] = true
					curve.points[#curve.points + 1] = { day = day.day, time = F.DayStart(day.day), v = totals[1] / totals[2],
						count = totals[2] }
				end
			end
			if #curve.points > 0 then
				curves[#curves + 1] = curve
			end
		end
	end
	local kept = {}
	for _, day in ipairs(days) do
		if used[day] then
			kept[#kept + 1] = { day = day.day, time = F.DayStart(day.day) }
		end
	end
	return curves, kept
end

-- Bornes d'une échelle, avec une marge ; valeurs égales : la courbe au milieu.
local function Bounds(points, field, minSpan)
	local low, high = math.huge, -math.huge
	for _, point in ipairs(points) do
		low, high = math.min(low, point[field]), math.max(high, point[field])
	end
	local margin = math.max((high - low) * 0.1, (minSpan - (high - low)) / 2)
	return math.max(0, low - margin), high + margin
end

-- Répartitions de membres { name, class, level, race } : niveaux par dizaines (niveau maximum à
-- part ; inconnu : « ? »), classes, races.
local function Distributions(members)
	local function Group(keyOf, describe)
		local groups, list = {}, {}
		for _, member in ipairs(members) do
			local key = keyOf(member)
			local group = groups[key]
			if not group then
				group = describe(key)
				group.count, group.names = 0, {}
				groups[key] = group
				list[#list + 1] = group
			end
			group.count = group.count + 1
			group.names[group.count] = ClassText(member.name, member.class)
		end
		table.sort(list, function(a, b)
			if a.order or b.order then
				return (a.order or 0) > (b.order or 0)
			elseif a.count ~= b.count then
				return a.count > b.count
			end
			return a.label < b.label
		end)
		return list
	end
	local levels = Group(function(member)
		if not member.level then
			return -1
		end
		return member.level >= MAX_LEVEL and MAX_LEVEL or math.floor(member.level / 10) * 10
	end, function(low)
		return { order = low + 1, color = GOLD, label = low < 0 and "?" or low == MAX_LEVEL and tostring(low)
			or math.max(1, low) .. " - " .. low + 9 }
	end)
	local classes = Group(function(member)
		return member.class
	end, function(class)
		local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
		return { color = color and { color.r, color.g, color.b } or GOLD,
			label = LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[class] or class }
	end)
	local races = Group(function(member)
		return member.race
	end, function(race)
		return { color = { 0.62, 0.47, 0.25 }, label = race ~= "" and race or L["Inconnue"] }
	end)
	return { { title = L["Niveaux"], bars = levels }, { title = L["Classes"], bars = classes },
		{ title = L["Races"], bars = races } }
end

-- Zone défilante d'une page de graphiques : { cadre défilant, cadre du contenu }.
local function ScrollCanvas(page)
	local scroll = CreateFrame("ScrollFrame", nil, page)
	scroll:SetPoint("TOPLEFT", 8, 0)
	scroll:SetPoint("BOTTOMRIGHT", -22, 6)
	local canvas = CreateFrame("Frame", nil, scroll)
	canvas:SetSize(1, 1)
	scroll:SetScrollChild(canvas)
	scroll:EnableMouseWheel(true)
	local scrollBar = CreateFrame("EventFrame", nil, page, "MinimalScrollBar")
	scrollBar:SetPoint("TOPLEFT", scroll, "TOPRIGHT", 6, 0)
	scrollBar:SetPoint("BOTTOMLEFT", scroll, "BOTTOMRIGHT", 6, 0)
	ScrollUtil.InitScrollFrameWithScrollBar(scroll, scrollBar)
	scroll:SetScript("OnMouseWheel", function(_, delta)
		scrollBar:ScrollStepInDirection(-delta)
	end)
	scroll:HookScript("OnScrollRangeChanged", function(self)
		scrollBar:SetShown(self:GetVerticalScrollRange() > 0)
	end)
	if P.SkinScrollBar then
		P.SkinScrollBar(scrollBar)
	end
	scrollBar:Hide() -- montrée si le contenu dépasse
	return scroll, canvas
end

-- Barres des répartitions ; group = { label, color, count, names (infobulle), text (sinon le nombre) }.
local function BarPool(canvas)
	return Pool(function()
		local bar = CreateFrame("Frame", nil, canvas)
		bar:SetHeight(BAR_H)
		bar:EnableMouse(true)
		bar.label = bar:CreateFontString(nil, "OVERLAY", Font("GameFontHighlightSmall"))
		bar.label:SetPoint("LEFT")
		bar.label:SetWidth(96)
		bar.label:SetJustifyH("LEFT")
		bar.label:SetWordWrap(false)
		bar.fill = bar:CreateTexture(nil, "ARTWORK")
		bar.fill:SetPoint("LEFT", 100, 0)
		bar.fill:SetHeight(BAR_H - 6)
		bar.value = bar:CreateFontString(nil, "OVERLAY", Font("GameFontHighlightSmall"))
		bar.value:SetPoint("LEFT", bar.fill, "RIGHT", 4, 0)
		local hover = bar:CreateTexture(nil, "BACKGROUND")
		hover:SetAllPoints()
		hover:SetColorTexture(1, 1, 1, 0.07)
		hover:Hide()
		bar:SetScript("OnEnter", function(self)
			hover:Show()
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:AddLine(("%s : %s"):format(self.group.label, self.group.text or self.group.count))
			local names = {}
			for i = 1, math.min(40, #self.group.names) do
				names[i] = self.group.names[i]
			end
			if #names > 0 then
				GameTooltip:AddLine(table.concat(names, ", "), 1, 1, 1)
			end
			if #self.group.names > 40 then
				GameTooltip:AddLine(L["et %d de plus"]:format(#self.group.names - 40), 0.7, 0.7, 0.7)
			end
			H.ShowTooltip()
		end)
		bar:SetScript("OnLeave", function()
			hover:Hide()
			GameTooltip:Hide()
		end)
		return bar
	end)
end

-- Pose les blocs de barres sous y, chacun dans la colonne la plus courte ; renvoie le bas du contenu.
local function DrawBlocks(blocks, total, width, y, Heading, bars)
	local columns = width >= 780 and 3 or width >= 480 and 2 or 1
	local columnWidth = (width - (columns - 1) * 20) / columns
	local bottoms = {}
	for i = 1, columns do
		bottoms[i] = y
	end
	for _, block in ipairs(blocks) do
		local column = 1
		for i = 2, columns do
			if bottoms[i] < bottoms[column] then
				column = i
			end
		end
		local left, top = (column - 1) * (columnWidth + 20), bottoms[column]
		Heading(block.title, left, top)
		top = top + 20
		local most = 1
		for _, group in ipairs(block.bars) do
			most = math.max(most, group.count)
		end
		for _, group in ipairs(block.bars) do
			local bar = bars.Acquire()
			bar.group = group
			bar:ClearAllPoints()
			bar:SetPoint("TOPLEFT", left, -top)
			bar:SetWidth(columnWidth)
			bar.label:SetText(group.label)
			bar.fill:SetWidth(math.max(2, (columnWidth - 170) * group.count / most))
			bar.fill:SetColorTexture(group.color[1], group.color[2], group.color[3], 0.85)
			bar.value:SetText(group.text or ("%d |cff999999(%d %%)|r"):format(group.count, Mix(group.count, total)))
			top = top + BAR_H
		end
		bottoms[column] = top + 14
	end
	return math.max(unpack(bottoms))
end

-- Cadre d'un graphique : fond, repère vertical et infobulle suivant la souris (plot.Hover(x) remplit
-- l'infobulle et renvoie la position du repère).
local function CreatePlot(canvas)
	local plot = CreateFrame("Frame", nil, canvas)
	plot:SetHeight(CHART_H)
	plot:EnableMouse(true)
	local back = plot:CreateTexture(nil, "BACKGROUND")
	back:SetAllPoints()
	back:SetColorTexture(1, 1, 1, 0.04)
	plot.grid = Pool(function()
		local line = plot:CreateTexture(nil, "BORDER")
		line:SetColorTexture(1, 1, 1, 0.1)
		line:SetHeight(1)
		return line
	end)
	plot.lines = Pool(function()
		return H.CreateSmoothLine(plot)
	end)
	plot.columns = Pool(function()
		return plot:CreateTexture(nil, "ARTWORK")
	end)
	plot.dots = Pool(function()
		return H.CreateDot(plot, 6)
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

local function BuildCharts(page)
	local scroll, canvas = ScrollCanvas(page)

	local PlaceRanks = RankChips(canvas)
	local headings = TextPool(canvas, "GameFontNormal")
	local labels = TextPool(canvas, "GameFontHighlightSmall")

	-- Courbe : échelle du niveau moyen à gauche (dorée), du nombre de membres à droite (bleue).
	local plot = CreateFrame("Frame", nil, canvas)
	plot:SetHeight(CHART_H)
	plot:EnableMouse(true)
	local back = plot:CreateTexture(nil, "BACKGROUND")
	back:SetAllPoints()
	back:SetColorTexture(1, 1, 1, 0.04)
	local grid = Pool(function()
		local line = plot:CreateTexture(nil, "BORDER")
		line:SetColorTexture(1, 1, 1, 0.1)
		line:SetHeight(1)
		return line
	end)
	local lines = Pool(function()
		return H.CreateSmoothLine(plot)
	end)
	local dots = Pool(function()
		return H.CreateDot(plot, 6)
	end)
	local waiting = plot:CreateFontString(nil, "OVERLAY", Font("GameFontDisable"))
	waiting:SetPoint("BOTTOMLEFT", 10, 6)
	waiting:SetPoint("BOTTOMRIGHT", -10, 6)
	waiting:SetText(L["Un point par jour où l'un de vos personnages de la guilde est connecté : la courbe se remplit au fil des jours."])
	local cursor = plot:CreateTexture(nil, "OVERLAY")
	cursor:SetColorTexture(1, 1, 1, 0.4)
	cursor:SetWidth(1)
	cursor:Hide()
	local points = {}
	local shownPoint
	local function Track(self)
		local x = GetCursorPosition() / self:GetEffectiveScale() - (self:GetLeft() or 0)
		local best
		for _, point in ipairs(points) do
			if not best or math.abs(point.x - x) < math.abs(best.x - x) then
				best = point
			end
		end
		if not best or best == shownPoint then
			return
		end
		shownPoint = best
		cursor:ClearAllPoints()
		cursor:SetPoint("TOPLEFT", best.x, 0)
		cursor:SetPoint("BOTTOMLEFT", best.x, 0)
		cursor:Show()
		GameTooltip:SetOwner(self, "ANCHOR_NONE")
		GameTooltip:SetPoint("BOTTOM", self, "TOPLEFT", best.x, 4)
		GameTooltip:AddLine(DateText(best.day))
		GameTooltip:AddDoubleLine(L["Niveau moyen"], ("%.1f"):format(best.average), GOLD[1], GOLD[2], GOLD[3], 1, 1, 1)
		GameTooltip:AddDoubleLine(L["Membres"], best.count, BLUE[1], BLUE[2], BLUE[3], 1, 1, 1)
		H.ShowTooltip()
	end
	local function Leave(self)
		self:SetScript("OnUpdate", nil)
		shownPoint = nil
		cursor:Hide()
		GameTooltip:Hide()
	end
	plot:SetScript("OnEnter", function(self)
		self:SetScript("OnUpdate", Track)
	end)
	plot:SetScript("OnLeave", Leave)
	plot:SetScript("OnHide", Leave)

	local bars = BarPool(canvas)
	local rankPlot = CreatePlot(canvas)

	local function Label(text, color, point, x, y)
		local label = labels.Acquire()
		label:SetText(text)
		label:SetTextColor(color[1], color[2], color[3])
		label:ClearAllPoints()
		label:SetPoint(point, canvas, "TOPLEFT", x, y)
		return label
	end

	local function DrawCurve(width, top)
		local plotWidth = width - 2 * AXIS_W
		plot:ClearAllPoints()
		plot:SetPoint("TOPLEFT", AXIS_W, -top)
		plot:SetWidth(plotWidth)
		points, shownPoint = CurvePoints(plotWidth), nil
		waiting:SetShown(#points < 2)
		if #points == 0 then
			return
		end
		local first, last = points[1].time, points[#points].time
		local lowLevel, highLevel = Bounds(points, "average", 2)
		local lowCount, highCount = Bounds(points, "count", 4)
		for i = 0, 2 do
			local y = CHART_H * i / 2
			local line = grid.Acquire()
			line:ClearAllPoints()
			line:SetPoint("BOTTOMLEFT", 0, y)
			line:SetPoint("BOTTOMRIGHT", 0, y)
			Label(("%.1f"):format(lowLevel + (highLevel - lowLevel) * i / 2), GOLD, "RIGHT", AXIS_W - 4, y - top - CHART_H)
			Label(("%d"):format(math.floor(lowCount + (highCount - lowCount) * i / 2 + 0.5)), BLUE, "LEFT",
				width - AXIS_W + 4, y - top - CHART_H)
		end
		local grey = { 0.6, 0.6, 0.6 }
		Label(DateText(points[1].day), grey, "TOPLEFT", AXIS_W, -top - CHART_H - 3)
		if last > first then
			Label(DateText(points[#points].day), grey, "TOPRIGHT", width - AXIS_W, -top - CHART_H - 3)
		end
		local function Series(field, low, high, color)
			local previous
			for _, point in ipairs(points) do
				point.x = last > first and (point.time - first) / (last - first) * plotWidth or plotWidth / 2
				local y = (point[field] - low) / (high - low) * CHART_H
				if previous then
					local line = lines.Acquire()
					line:SetVertexColor(color[1], color[2], color[3], 0.95)
					line:SetStartPoint("BOTTOMLEFT", plot, previous.x, previous.y)
					line:SetEndPoint("BOTTOMLEFT", plot, point.x, y)
				end
				if #points <= 31 then
					local dot = dots.Acquire()
					dot:SetVertexColor(color[1], color[2], color[3], 1)
					dot:ClearAllPoints()
					dot:SetPoint("CENTER", plot, "BOTTOMLEFT", point.x, y)
				end
				previous = { x = point.x, y = y }
			end
		end
		Series("count", lowCount, highCount, BLUE)
		Series("average", lowLevel, highLevel, GOLD)
	end

	-- Niveau moyen de chaque grade au fil des jours : légende, puis une courbe par grade coché. Renvoie le bas.
	local function DrawRanks(width, top, Heading)
		local plotWidth = width - AXIS_W - 6
		local curves, days = RankCurves(plotWidth)
		rankPlot:SetShown(#curves > 0)
		if #curves == 0 then
			return top
		end
		Heading(L["Niveau moyen par grade"], 0, top)
		top = top + 20
		local x = 0
		for _, curve in ipairs(curves) do
			local last = curve.points[#curve.points]
			local name = curve.rank.name ~= "" and curve.rank.name or "?"
			local label = Label(name .. (" |cffffffff%.1f|r"):format(last.v), curve.color, "TOPLEFT", x, -top)
			local labelWidth = math.ceil(label:GetStringWidth()) + 14
			if x > 0 and x + labelWidth > width then
				x, top = 0, top + 14
				label:ClearAllPoints()
				label:SetPoint("TOPLEFT", canvas, "TOPLEFT", 0, -top)
			end
			x = x + labelWidth
		end
		top = top + 20
		rankPlot:ClearAllPoints()
		rankPlot:SetPoint("TOPLEFT", AXIS_W, -top)
		rankPlot:SetWidth(plotWidth)
		local all = {}
		for _, curve in ipairs(curves) do
			for _, point in ipairs(curve.points) do
				all[#all + 1] = point
			end
		end
		local low, high = Bounds(all, "v", 4)
		local grey = { 0.6, 0.6, 0.6 }
		for i = 0, 2 do
			local y = CHART_H * i / 2
			local line = rankPlot.grid.Acquire()
			line:ClearAllPoints()
			line:SetPoint("BOTTOMLEFT", 0, y)
			line:SetPoint("BOTTOMRIGHT", 0, y)
			Label(("%.0f"):format(low + (high - low) * i / 2), grey, "RIGHT", AXIS_W - 4, y - top - CHART_H)
		end
		local first, last = days[1].time, days[#days].time
		Label(DateText(days[1].day), grey, "TOPLEFT", AXIS_W, -top - CHART_H - 3)
		if last > first then
			Label(DateText(days[#days].day), grey, "TOPRIGHT", AXIS_W + plotWidth, -top - CHART_H - 3)
		end
		local function X(time)
			return last > first and (time - first) / (last - first) * plotWidth or plotWidth / 2
		end
		for _, curve in ipairs(curves) do
			local color, px, py = curve.color, nil, nil
			for _, point in ipairs(curve.points) do
				local cx, cy = X(point.time), (point.v - low) / (high - low) * CHART_H
				if px then
					local line = rankPlot.lines.Acquire()
					line:SetVertexColor(color[1], color[2], color[3], 0.95)
					line:SetStartPoint("BOTTOMLEFT", rankPlot, px, py)
					line:SetEndPoint("BOTTOMLEFT", rankPlot, cx, cy)
				end
				-- Points marqués si les jours sont peu nombreux ; toujours pour un grade vu un seul jour.
				if #days <= 31 or #curve.points == 1 then
					local dot = rankPlot.dots.Acquire()
					dot:SetVertexColor(color[1], color[2], color[3], 1)
					dot:ClearAllPoints()
					dot:SetPoint("CENTER", rankPlot, "BOTTOMLEFT", cx, cy)
				end
				px, py = cx, cy
			end
		end
		-- Jour relevé le plus proche de la souris : niveau moyen et nombre de membres de chaque grade.
		rankPlot.Hover = function(cx)
			local best = days[1]
			for _, day in ipairs(days) do
				if math.abs(X(day.time) - cx) < math.abs(X(best.time) - cx) then
					best = day
				end
			end
			GameTooltip:AddLine(DateText(best.day))
			for _, curve in ipairs(curves) do
				for _, point in ipairs(curve.points) do
					if point.day == best.day then
						local color = curve.color
						GameTooltip:AddDoubleLine((curve.rank.name ~= "" and curve.rank.name or "?")
							.. " |cff999999(" .. point.count .. ")|r", ("%.1f"):format(point.v), color[1], color[2], color[3], 1, 1, 1)
					end
				end
			end
			return X(best.time)
		end
		return top + CHART_H + 26
	end

	function page.Render()
		for _, pool in ipairs({ headings, labels, grid, lines, dots, bars, rankPlot.grid, rankPlot.lines, rankPlot.dots }) do
			pool.Release()
		end
		local width = math.max(300, scroll:GetWidth())
		local y = PlaceRanks(current.ranks, 0, 0, width) + 12

		local members = {}
		for _, member in ipairs(current.members) do
			if not offRanks[member.rank] then
				members[#members + 1] = member
			end
		end
		local total = #members
		local function Heading(text, left, top)
			local heading = headings.Acquire()
			heading:SetText(text)
			heading:ClearAllPoints()
			heading:SetPoint("TOPLEFT", left, -top)
			return heading
		end
		Heading(L["Niveau moyen"], 0, y)
		local right = headings.Acquire()
		right:SetText("|cff66b2ff" .. L["Nombre de membres (%d)"]:format(total) .. "|r") -- BLUE
		right:ClearAllPoints()
		right:SetPoint("TOPRIGHT", canvas, "TOPLEFT", width, -y)
		y = y + 24
		DrawCurve(width, y)
		y = DrawRanks(width, y + CHART_H + 26, Heading)

		canvas:SetSize(width, DrawBlocks(Distributions(members), total, width, y, Heading, bars))
	end
end

-- Outils partagés avec Graphiques.lua (chargé après ce fichier).
ns.G = { CreatePlot = CreatePlot, Pool = Pool, TextPool = TextPool, DateText = DateText, Bounds = Bounds, Distributions = Distributions,
	ScrollCanvas = ScrollCanvas, BarPool = BarPool, DrawBlocks = DrawBlocks, GOLD = GOLD }

-- PANNEAU -----------------------------------------------------------------------------------------

local TABS = {
	{ key = "chronique", label = L["Chronique"], build = BuildChronicle,
		tip = L["Ce qui s'est passé dans la guilde, jour par jour, et ce qui est prévu au calendrier."] },
	{ key = "membres", label = L["Membres"], build = BuildMembers, tip = L["Liste des membres, triable par colonne."] },
	{ key = "frise", label = L["Frise"], build = BuildTimeline, tip = L["Événements de la guilde sur une frise chronologique."] },
	{ key = "graphiques", label = L["Graphiques"], build = BuildCharts,
		tip = L["Niveau moyen et nombre de membres au fil des jours, niveau moyen par grade, répartition des niveaux, des classes et des races."] },
}

local function GuildName(key)
	local record = current.records[key]
	local name = record and record.entry.name or key:match("^[^@]+") or key
	-- Même nom sur deux royaumes : royaume précisé.
	for other in pairs(current.records) do
		if other ~= key and other:match("^[^@]+") == key:match("^[^@]+") then
			return (key:gsub("@", " - "))
		end
	end
	return name
end

local function ChooseGuild(button)
	if not current.several then
		return
	end
	local keys = {}
	for key in pairs(current.records) do
		keys[#keys + 1] = key
	end
	if current.mine and not current.records[current.mine] then
		keys[#keys + 1] = current.mine
	end
	table.sort(keys)
	local open = P.ContextMenu or (MenuUtil and MenuUtil.CreateContextMenu)
	open(button, function(_, root)
		root:CreateTitle(L["Guilde à afficher"])
		for _, key in ipairs(keys) do
			root:CreateRadio(GuildName(key), function(value)
				return value == current.key
			end, function(value)
				chosen = value ~= current.mine and value or nil
				friseState.anchor = nil
				offRanks = {}
				ns.RefreshGuild()
				return MenuResponse and MenuResponse.Close
			end, key)
		end
	end)
end

function Render()
	local ready = current and current.entry ~= nil
	for _, tab in ipairs(tabs) do
		if tab.key == currentTab then
			tab:LockHighlight()
		else
			tab:UnlockHighlight()
		end
		pages[tab.key]:SetShown(ready and tab.key == currentTab)
	end
	if ready then
		pages[currentTab].Render()
	end
end

function ns.BuildGuild(parent)
	panel = P.CreatePanel(parent, "")
	panel.header:SetText("")
	tabs, pages = {}, {}
	local previous
	for _, spec in ipairs(TABS) do
		local tab = H.MakeButton(panel, spec.label, 60, function()
			currentTab = spec.key
			Render()
		end, spec.tip)
		tab.key = spec.key
		tab:SetWidth(math.max(60, math.ceil(tab:GetFontString():GetStringWidth()) + 14))
		if previous then
			tab:SetPoint("LEFT", previous, "RIGHT", 2, 0)
		else
			tab:SetPoint("TOPLEFT", 8, -7)
		end
		tabs[#tabs + 1] = tab
		previous = tab
		local page = CreateFrame("Frame", nil, panel)
		page:SetPoint("TOPLEFT", 0, -32)
		page:SetPoint("BOTTOMRIGHT")
		page:Hide()
		spec.build(page)
		pages[spec.key] = page
	end

	guildButton = CreateFrame("Button", nil, panel)
	guildButton:SetPoint("TOPRIGHT", -10, -7)
	guildButton:SetPoint("LEFT", previous, "RIGHT", 8, 0)
	guildButton:SetHeight(18)
	guildButton.text = guildButton:CreateFontString(nil, "OVERLAY", Font("GameFontNormal"))
	guildButton.text:SetAllPoints()
	guildButton.text:SetJustifyH("RIGHT")
	guildButton.text:SetWordWrap(false)
	guildButton:SetScript("OnClick", ChooseGuild)
	guildButton:SetScript("OnEnter", function(self)
		if not (current and current.key) then
			return
		end
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
		GameTooltip:AddLine((current.key:gsub("@", " - ")))
		local entry = current.entry
		if entry then
			GameTooltip:AddLine(L["%d membres"]:format(#current.members), 1, 1, 1)
			if entry.at then
				GameTooltip:AddLine(L["Dernier relevé : %s à %s"]:format(DateText(ns.DayOf(entry.at)), date("%H:%M", entry.at)), 1, 1, 1)
			end
		end
		if current.several then
			GameTooltip:AddLine(L["Clic : choisir une autre guilde."], 1, 1, 1)
		end
		H.ShowTooltip()
	end)
	guildButton:SetScript("OnLeave", GameTooltip_Hide)

	emptyText = panel:CreateFontString(nil, "OVERLAY", Font("GameFontDisable"))
	emptyText:SetPoint("TOPLEFT", 14, -44)
	emptyText:SetPoint("RIGHT", -14, 0)
	emptyText:SetJustifyH("LEFT")

	-- Largeur ou hauteur changée : page redessinée, une fois par image.
	local pending
	panel:SetScript("OnSizeChanged", function()
		if pending or not panel:IsVisible() then
			return
		end
		pending = true
		C_Timer.After(0, function()
			pending = nil
			if panel:IsVisible() and current then
				Render()
			end
		end)
	end)
	if P.SkinPanel then
		P.SkinPanel(panel)
	end
	return panel
end

-- Relit les relevés et redessine la vue, si elle est affichée (aussi après chaque relevé, Guilde.lua).
function ns.RefreshGuild()
	if not panel or not panel:IsVisible() then
		return
	end
	current = BuildModel()
	guildButton.text:SetText(current.key and (GuildName(current.key) .. (current.several and " |cff66bbff[+]|r" or "")) or "")
	emptyText:SetShown(not current.entry)
	if not current.entry then
		emptyText:SetText(current.key and L["Premier relevé de la guilde en cours : il est fait une quinzaine de secondes après la connexion, hors combat."]
			or L["Ce personnage n'est dans aucune guilde, et aucune guilde n'a encore été relevée."])
	end
	Render()
end
