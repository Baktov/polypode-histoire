-- Polypode Histoire: Guilde — essai de lecture des données de guilde (chronique de guilde, étape 1)

local _, ns = ...
local P = Polypode -- dépendance obligatoire (## Dependencies: Polypode), chargée avant nous
local L = ns.L

-- Essai (1.29.0 ; 1.29.1 : nouvelles triées, membres de la communauté) avant la chronique de guilde du site : /poly guilde (alias guild) demande au jeu
-- les nouvelles de guilde, le journal des membres, la liste des membres, les métiers de guilde et le
-- calendrier, attend WAIT secondes, puis lit tout : résumé dans la discussion, détail rangé dans
-- PolypodeHistoireData.guildTest[jeu] (lu hors jeu, fichier écrit à la fermeture). Rien n'est
-- envoyé ni noté au journal. Chaque lecture est protégée : une fonction absente ou qui échoue
-- (WoW Forever) est notée comme telle. Échantillons bornés (SAMPLE) : ni notes des membres ni
-- textes longs, seulement leur présence.

local WAIT = 8
local SAMPLE = 40
local IS_RETAIL = (select(4, GetBuildInfo()) or 0) >= 100000

local function Say(text, r, g, b)
	if DEFAULT_CHAT_FRAME then
		DEFAULT_CHAT_FRAME:AddMessage("|cff33ff99Polypode Histoire|r : " .. text, r or 1, g or 1, b or 1)
	end
end

-- Valeur lisible : les valeurs secrètes (Midnight) ne sont jamais lues.
local function Text(value)
	if value == nil then
		return ""
	end
	if issecretvalue and issecretvalue(value) then
		return "<secret>"
	end
	return (tostring(value):gsub("[\r\n|~]", " "))
end

local function Join(...)
	local parts = {}
	for i = 1, select("#", ...) do
		parts[i] = Text((select(i, ...)))
	end
	return table.concat(parts, "~")
end

-- Appelle fn(...) si elle existe ; renvoie ok, résultats (ok faux : absente ou erreur).
local function Try(fn, ...)
	if type(fn) ~= "function" then
		return false, "absent"
	end
	return pcall(fn, ...)
end

local function Request()
	Try(C_GuildInfo and C_GuildInfo.GuildRoster or GuildRoster)
	Try(QueryGuildEventLog)
	Try(C_GuildInfo and C_GuildInfo.QueryGuildNews)
	-- Comme l'onglet Nouvelles de Blizzard (GuildNews.lua) : la liste n'est remplie qu'après le tri.
	Try(QueryGuildNews)
	Try(GuildNewsSort, 0)
	Try(QueryGuildRecipes)
	Try(C_Calendar and C_Calendar.OpenCalendar)
end

-- Membres vus comme une communauté (1.29.1) : race (numéro, sans cache), deux métiers et leur niveau,
-- cote Mythique+ ; c'est la source de la liste des membres de Blizzard.
local function ReadClub(section)
	local club = C_Club
	local okId, clubId = Try(club and club.GetGuildClubId)
	if not (okId and clubId) then
		section.count = "absent"
		return
	end
	local okList, members = Try(club.GetClubMembers, clubId)
	if not (okList and type(members) == "table") then
		section.count = "erreur : " .. Text(members)
		return
	end
	section.count = #members
	local races, professions, scores = 0, 0, 0
	for i, memberId in ipairs(members) do
		local okInfo, info = Try(club.GetMemberInfo, clubId, memberId)
		if okInfo and type(info) == "table" then
			if info.race then
				races = races + 1
			end
			if info.profession1ID or info.profession2ID then
				professions = professions + 1
			end
			if info.overallDungeonScore and info.overallDungeonScore > 0 then
				scores = scores + 1
			end
			if #section.lines < SAMPLE then
				section.lines[#section.lines + 1] = Join(info.name, info.race, info.classID, info.level,
					info.guildRank, info.profession1Name, info.profession1Rank, info.profession2Name,
					info.profession2Rank, info.overallDungeonScore, info.achievementPoints)
			end
		end
	end
	section.races, section.professions, section.scores = races, professions, scores
end

local function ReadNews(section)
	local ok, count = Try(GetNumGuildNews)
	section.count = ok and count or ("erreur : " .. Text(count))
	if not (ok and type(count) == "number") then
		return
	end
	for i = 1, math.min(count, SAMPLE) do
		local okInfo, info = Try(C_GuildInfo and C_GuildInfo.GetGuildNewsInfo, i)
		if okInfo and type(info) == "table" then
			section.lines[#section.lines + 1] = Join(info.newsType, info.whoText, info.whatText, info.newsDataID,
				-- Jour et mois comptés depuis 0 (GuildUtil.lua de Blizzard : day + 1, month + 1) ; année brute.
				info.data and info.data[1], string.format("%s/%02d/%02d", Text(info.year),
				(info.month or 0) + 1, (info.day or 0) + 1), info.guildMembersPresent,
				info.isSticky and "sticky" or "", info.isHeader and "header" or "")
		else
			section.lines[#section.lines + 1] = "erreur : " .. Text(info)
		end
	end
end

local function ReadEventLog(section)
	local ok, count = Try(GetNumGuildEvents)
	section.count = ok and count or ("erreur : " .. Text(count))
	if not (ok and type(count) == "number") then
		return
	end
	for i = 1, math.min(count, SAMPLE) do
		-- type, joueur 1, joueur 2, grade, puis années, mois, jours, heures écoulés depuis.
		local okInfo, kind, p1, p2, rank, y, m, d, h = Try(GetGuildEventInfo, i)
		section.lines[#section.lines + 1] = okInfo and Join(kind, p1, p2, rank, y, m, d, h)
			or ("erreur : " .. Text(kind))
	end
end

local function ReadRoster(section)
	local ok, total, online = Try(GetNumGuildMembers)
	section.count = ok and total or ("erreur : " .. Text(total))
	section.online = ok and online or nil
	if not (ok and type(total) == "number") then
		return
	end
	local races, notes, officerNotes = 0, 0, 0
	for i = 1, total do
		local okInfo, name, rankName, rankIndex, level, classLabel, zone, note, officerNote, isOnline, _, class,
			points, _, _, _, _, guid = Try(GetGuildRosterInfo, i)
		if okInfo then
			local race
			if guid and not (issecretvalue and issecretvalue(guid)) then
				local okRace, _, _, raceLabel = Try(GetPlayerInfoByGUID, guid)
				race = okRace and raceLabel or nil
			end
			if race and race ~= "" then
				races = races + 1
			end
			if note and note ~= "" then
				notes = notes + 1
			end
			if officerNote and officerNote ~= "" then
				officerNotes = officerNotes + 1
			end
			if i <= SAMPLE then
				local okLast, years, months, days, hours = Try(GetGuildRosterLastOnline, i)
				section.lines[#section.lines + 1] = Join(name, rankName, rankIndex, level, class or classLabel,
					race or "?", zone, isOnline and "en ligne" or "", points,
					okLast and string.format("%s/%s/%s/%s", Text(years), Text(months), Text(days), Text(hours)) or "")
			end
		elseif i <= SAMPLE then
			section.lines[#section.lines + 1] = "erreur : " .. Text(name)
		end
	end
	section.races, section.notes, section.officerNotes = races, notes, officerNotes
end

local function ReadCrafts(section)
	local ok, count = Try(GetNumGuildTradeSkill)
	section.count = ok and count or ("erreur : " .. Text(count))
	if not (ok and type(count) == "number") then
		return
	end
	local headers = 0
	for i = 1, count do
		local okInfo, skillID, _, _, headerName, numOnline, _, numPlayers, playerName, _, class, _, _, skill =
			Try(GetGuildTradeSkillInfo, i)
		if okInfo and headerName then
			headers = headers + 1
			section.lines[#section.lines + 1] = Join("métier", skillID, headerName, numPlayers, numOnline)
		elseif okInfo and #section.lines < SAMPLE then
			section.lines[#section.lines + 1] = Join("artisan", skillID, playerName, class, skill)
		end
	end
	section.headers = headers
end

local function ReadCalendar(section)
	local calendar = C_Calendar
	local ok, count = Try(calendar and calendar.GetNumGuildEvents)
	section.count = ok and count or ("erreur : " .. Text(count))
	if not (ok and type(count) == "number") then
		return
	end
	for i = 1, math.min(count, SAMPLE) do
		local okInfo, info = Try(calendar.GetGuildEventInfo, i)
		if okInfo and type(info) == "table" then
			section.lines[#section.lines + 1] = Join(info.eventID, info.title, info.eventType, info.calendarType,
				string.format("%04d-%02d-%02d %02d:%02d", info.year or 0, info.month or 0, info.monthDay or 0,
				info.hour or 0, info.minute or 0))
		else
			section.lines[#section.lines + 1] = "erreur : " .. Text(info)
		end
	end
end

-- Texte affiché d'un état « oui » / « vide » (rapport en français, lu hors jeu).
local function Shown(state)
	if state == "oui" then
		return L["oui"]
	elseif state == "vide" then
		return L["vide"]
	end
	return state
end

-- Lit tout, range le rapport et l'affiche.
local function Collect()
	local okGuild, guild, rankName, rankIndex, guildRealm = Try(GetGuildInfo, "player")
	local report = {
		at = GetServerTime(),
		game = IS_RETAIL and "retail" or "forever",
		build = Join(GetBuildInfo()),
		guild = okGuild and Join(guild, guildRealm or GetRealmName()) or "",
		rank = okGuild and Join(rankName, rankIndex) or "",
		news = { lines = {} },
		log = { lines = {} },
		roster = { lines = {} },
		crafts = { lines = {} },
		calendar = { lines = {} },
		club = { lines = {} },
	}
	local okMotd, motd = Try(GetGuildRosterMOTD)
	report.motd = okMotd and (motd and motd ~= "" and "oui" or "vide") or ("erreur : " .. Text(motd))
	local okInfo, info = Try(GetGuildInfoText)
	report.info = okInfo and (info and info ~= "" and "oui" or "vide") or ("erreur : " .. Text(info))
	for name, read in pairs({ news = ReadNews, log = ReadEventLog, roster = ReadRoster, crafts = ReadCrafts,
		calendar = ReadCalendar, club = ReadClub }) do
		local okRead, err = pcall(read, report[name])
		if not okRead then
			report[name].count = "erreur : " .. Text(err)
		end
	end
	if PolypodeHistoireData then
		PolypodeHistoireData.guildTest = PolypodeHistoireData.guildTest or {}
		PolypodeHistoireData.guildTest[report.game] = report
	end

	Say(L["essai guilde (%s) : %s, grade %s"]:format(IS_RETAIL and "Retail" or "Forever", Text(guild),
		Text(rankName)), 0.4, 1, 0.4)
	Say(L["nouvelles : %s ; journal des membres : %s ; message du jour : %s ; infos : %s"]:format(
		Text(report.news.count), Text(report.log.count), Shown(report.motd), Shown(report.info)))
	Say(L["membres : %s (%s en ligne, race connue : %s) ; métiers : %s ; calendrier : %s"]:format(
		Text(report.roster.count), Text(report.roster.online), Text(report.roster.races),
		Text(report.crafts.headers or report.crafts.count), Text(report.calendar.count)))
	Say(L["communauté : %s membres, race : %s, métiers : %s, cote Mythique+ : %s"]:format(Text(report.club.count),
		Text(report.club.races), Text(report.club.professions), Text(report.club.scores)))
	for _, line in ipairs({ report.news.lines[1], report.log.lines[#report.log.lines], report.club.lines[1] }) do
		Say("  " .. line, 0.8, 0.8, 0.8)
	end
	Say(L["détail gardé pour le site : fermez le jeu (ou /reload) pour l'écrire."], 1, 0.82, 0)
end

local running = false
function ns.GuildTest()
	if running then
		return
	end
	if not (IsInGuild and IsInGuild()) then
		Say(L["pas dans une guilde."])
		return
	end
	running = true
	Request()
	Say(L["lecture des données de guilde (%d s)..."]:format(WAIT))
	C_Timer.After(WAIT, function()
		running = false
		local ok, err = pcall(Collect)
		if not ok then
			Say("erreur : " .. Text(err), 1, 0.3, 0.3)
		end
	end)
end

if P.RegisterSlashCommand then
	ns.OnLanguageApplied(function()
		P.RegisterSlashCommand("guilde", ns.GuildTest,
			L["essai : ce que le jeu donne de la guilde (nouvelles, membres, métiers, calendrier)"])
		P.RegisterSlashCommand("guild", ns.GuildTest) -- alias anglais, sans aide
	end)
end
