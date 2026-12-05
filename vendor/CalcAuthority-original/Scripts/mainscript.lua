local toWS = userMods.ToWString
local fromWS = userMods.FromWString
local LogInfo = LogInfo
local DnD = DnD
local json = json

local ClassColorsIcons = {
	["WARRIOR"]		= { r = 143/255; g = 119/255; b = 075/255; a = 1 },
	["PALADIN"]		= { r = 207/255; g = 220/255; b = 155/255; a = 1 },
	["STALKER"]		= { r = 150/255; g = 204/255; b = 086/255; a = 1 },
	["BARD"]		= { r = 106/255; g = 230/255; b = 223/255; a = 1 },
	["PRIEST"]		= { r = 255/255; g = 207/255; b = 123/255; a = 1 },
	["DRUID"]		= { r = 255/255; g = 118/255; b = 060/255; a = 1 },
	["PSIONIC"]		= { r = 221/255; g = 123/255; b = 245/255; a = 1 },
	["MAGE"]		= { r = 126/255; g = 159/255; b = 255/255; a = 1 },
	["NECROMANCER"]	= { r = 208/255; g = 069/255; b = 075/255; a = 1 },
	["ENGINEER"]	= { r = 140/255; g = 140/255; b = 120/255; a = 1 },
	["WARLOCK"]   	= { r = 125/255; g = 101/255; b = 219/255; a = 1 },
	["UNKNOWN"]		= { r = 100/255; g = 100/255; b = 100/255; a = 1 },
}
local checkpoints = {} --- индексированная с 1 таблица контрольных точек
local membersTable = {} --- индексированная с 1 таблица участников
local funSort = 2 --- текущая сортировка списка участников (по умолчанию - по имени)
local funSortReverse = false --- нужна ли обратная сортировка

--- true, если достигнут максимальный (100) уровень гильдии (при котором авторитет не начисляется)
local isGuildMaxLevel
---------------------------------------------------------------------------------
-- Виджеты
---------------------------------------------------------------------------------
-- главная кнопка
local wtShowBtn 			= mainForm:GetChildChecked("ShowBtn")

-- основное окно
local wtMainPanel 			= mainForm:GetChildChecked("MainPanel")
local wtList 				= wtMainPanel:GetChildChecked("List")
local wtTable				= wtMainPanel:GetChildChecked("Table")
local wtMemberPanel 		= wtTable:GetChildChecked("MemberPanel"):GetWidgetDesc()
local wtDateTimePanel 		= wtList:GetChildChecked("DateTimePanel"):GetWidgetDesc()
wtList:GetChildChecked("DateTimePanel"):DestroyWidget()
wtTable:GetChildChecked("MemberPanel"):DestroyWidget()

---------------------------------------------------------------------------------------------------
--- Очищает контейнер от виджетов
---@param wtCont ScrollableContainerSafe
local function ClearContainer(wtCont)
	local count = wtCont:GetElementCount()-1
	if count >= 0 then
		for i = count, 0, -1 do
			local wt = wtCont:At( i )
			wt:DestroyWidget()
		end
		--wtCont:RemoveItems()
	end
end

--- Преобразует таблицу с датой/временем в строку с датой/временем
---@param date LuaFullDateTime для участников неполная (только y,m,d)
local function GetDateString(date)
	local dateString = ""
	if date.d < 10 then dateString = dateString.."0" end
	dateString = dateString..tostring(date.d).."."
	if date.m < 10 then	dateString = dateString.."0" end
	dateString = dateString..tostring(date.m).."."
	dateString = dateString..tostring(date.y)
	if date.h then
		dateString = dateString.." "
		if date.h < 10 then	dateString = dateString.."0" end
		dateString = dateString..tostring(date.h)..":"
		if date.min then
			if date.min < 10 then dateString = dateString.."0" end
			dateString = dateString..tostring(date.min)..":"
		end
		if date.s then
			if date.s < 10 then dateString = dateString.."0" end
			dateString = dateString..tostring(date.s)
		end
	end
	return dateString
end

--- Сбрасывает сортировку
local function ResetVariants()
	local l_wtMainPanel = wtMainPanel
	l_wtMainPanel:GetChildChecked("Name"):GetChildChecked("Arrow"):SetVariant(0)
	l_wtMainPanel:GetChildChecked("Class"):GetChildChecked("Arrow"):SetVariant(0)
	l_wtMainPanel:GetChildChecked("Tabard"):GetChildChecked("Arrow"):SetVariant(0)
	if isGuildMaxLevel then
		l_wtMainPanel:GetChildChecked("AuthorityFame"):GetChildChecked("Arrow"):SetVariant(0)
		l_wtMainPanel:GetChildChecked("AuthorityFameWithout"):GetChildChecked("Arrow"):SetVariant(0)
	else
		l_wtMainPanel:GetChildChecked("Authority"):GetChildChecked("Arrow"):SetVariant(0)
		l_wtMainPanel:GetChildChecked("AuthorityWithout"):GetChildChecked("Arrow"):SetVariant(0)
	end
	l_wtMainPanel:GetChildChecked("Loyalty"):GetChildChecked("Arrow"):SetVariant(0)
	l_wtMainPanel:GetChildChecked("Notes"):GetChildChecked("Arrow"):SetVariant(0)
	l_wtMainPanel:GetChildChecked("Fame"):GetChildChecked("Arrow"):SetVariant(0)
end

--- Обновляет контрольные точки
local function ReloadCheckpoints()
	local l_ClearContainer = ClearContainer
	local l_wtDateTimePanel = wtDateTimePanel
	local l_toWS = toWS
	local l_GetDateString = GetDateString
	local l_wtList = wtList
	l_ClearContainer(wtList)
	l_ClearContainer(wtTable)
	for _, v in ipairs(checkpoints) do
		local wtTmp = mainForm:CreateChildByDesc(l_wtDateTimePanel)
		wtTmp:GetChildChecked("Time"):SetVal("value", l_toWS(l_GetDateString(v.dateTime)))
		l_wtList:Insert(l_wtList:GetElementCount() , wtTmp)
	end
end

--- Сортировка по классу (Класс > Имя)
---@return boolean
local function sortClass(first, second)
	local result
	if first.newClass == second.newClass then
		local l_fromWS = fromWS
		result = l_fromWS(first.name:ToLower()) < l_fromWS(second.name:ToLower())
	else
		result = first.newClass < second.newClass
		if funSortReverse then result = not result end
	end
	return result
end

--- Сортировка по имени
---@return boolean
local function sortName(first, second)
	local result
	local l_fromWS = fromWS
	result = l_fromWS(first.name:ToLower()) < l_fromWS(second.name:ToLower())
	if funSortReverse then result = not result end
	return result
end

--- Сортировка по накидке (Накидка > Имя)
---@return boolean
local function sortTabard(first, second)
	local result
	if first.newTabard == second.newTabard then
		local l_fromWS = fromWS
		result = (l_fromWS(first.name:ToLower()) < l_fromWS(second.name:ToLower()))
	else
		result = first.newTabard > second.newTabard
		if funSortReverse then result = not result end
	end
	return result
end

--- Сортировка по авторитету (Авторитет > Имя)
---@return boolean
local function sortAuthority(first, second)
	local result
	if first.authority == second.authority then
		local l_fromWS = fromWS
		result = (l_fromWS(first.name:ToLower()) < l_fromWS(second.name:ToLower()))
	else
		result = first.authority < second.authority
		if funSortReverse then result = not result end
	end
	return result
end

--- Сортировка по авторитету без накидки (Авторитет без накидки > Имя)
---@return boolean
local function sortAuthorityWithout(first, second)
	local result
	if first.authorityWithout == second.authorityWithout then
		local l_fromWS = fromWS
		result = (l_fromWS(first.name:ToLower()) < l_fromWS(second.name:ToLower()))
	else
		result = first.authorityWithout < second.authorityWithout
		if funSortReverse then result = not result end
	end
	return result
end

--- Сортировка по верности (Верность > Имя)
---@return boolean
local function sortLoyalty(first, second)
	local result
	if first.loyalty == second.loyalty then
		local l_fromWS = fromWS
		result = (l_fromWS(first.name:ToLower()) < l_fromWS(second.name:ToLower()))
	else
		result = first.loyalty < second.loyalty
		if funSortReverse then result = not result end
	end
	return result
end

--- Сортировка по символам свершения (Символы > Имя)
---@return boolean
local function sortDeeds(first, second)
	local result
	if first.profit == second.profit then
		local l_fromWS = fromWS
		result = (l_fromWS(first.name:ToLower()) < l_fromWS(second.name:ToLower()))
	else
		result = first.profit < second.profit
		if funSortReverse then result = not result end
	end
	return result
end

--- Сортировка по комментариям (Комментарий > Имя)
---@return boolean
local function sortComment(first, second)
	local result
	if first.comment == second.comment then
		local l_fromWS = fromWS
		result = (l_fromWS(first.name:ToLower()) < l_fromWS(second.name:ToLower()))
	else
		result = first.comment < second.comment
		if funSortReverse then result = not result end
	end
	return result
end

--- Типы сортировки
local sortingOptions = {
	sortClass,
	sortName,
	sortTabard,
	sortAuthority,
	sortAuthorityWithout,
	sortLoyalty,
	sortDeeds,
	sortComment
}

--- Обновляет список участников
---@param sort number тип сортировки
---@param variant number по возрастанию 1, по убыванию 2
local function DrawMembers(sort, variant)
	local l_membersTable = membersTable
	local l_wtTable = wtTable
	local l_wtMemberPanel = wtMemberPanel
	local l_ClassColorsIcons = ClassColorsIcons
	local textureGroup = common.GetAddonRelatedTextureGroup("Common")
	ClearContainer(l_wtTable)
	if sort then
		funSort = sort
		if variant then funSortReverse = variant == 2 end
	else
		sort = funSort
	end
	table.sort(l_membersTable, sortingOptions[sort])
	for _, v in ipairs(l_membersTable) do
		local wtTmp = mainForm:CreateChildByDesc(l_wtMemberPanel)
		wtTmp:GetChildChecked("Name"):GetChildChecked("Text"):SetVal("value", v.name)
		if v.oldClass == v.newClass then
			wtTmp:GetChildChecked("OldClass"):Show(false)
		else
			wtTmp:GetChildChecked("OldClass"):SetBackgroundTexture(textureGroup:GetTexture(v.oldClass))
			wtTmp:GetChildChecked("OldClass"):SetBackgroundColor(l_ClassColorsIcons[v.oldClass])
			wtTmp:GetChildChecked("OldClass"):SetFade(0.5)
		end
		wtTmp:GetChildChecked("NewClass"):SetBackgroundTexture(textureGroup:GetTexture(v.newClass))
		wtTmp:GetChildChecked("NewClass"):SetBackgroundColor(l_ClassColorsIcons[v.newClass])
		if v.oldTabard == v.newTabard then
			wtTmp:GetChildChecked("OldTabard"):Show(false)
		else
			wtTmp:GetChildChecked("OldTabard"):SetBackgroundTexture(textureGroup:GetTexture(v.oldTabard))
			wtTmp:GetChildChecked("OldTabard"):SetFade(0.5)
		end
		wtTmp:GetChildChecked("NewTabard"):SetBackgroundTexture(textureGroup:GetTexture(v.newTabard))
		wtTmp:GetChildChecked("Authority"):GetChildChecked("Text"):SetVal("value", tostring(v.authority))
		wtTmp:GetChildChecked("AuthorityWithout"):GetChildChecked("Text"):SetVal("value", tostring(v.authorityWithout))
		wtTmp:GetChildChecked("Loyalty"):GetChildChecked("Text"):SetVal("value", tostring(v.loyalty))
		wtTmp:GetChildChecked("Comment"):GetChildChecked("Text"):SetVal("value", v.comment)
		wtTmp:GetChildChecked("Fame"):GetChildChecked("Text"):SetVal("value", tostring(v.profit))
		l_wtTable:Insert(l_wtTable:GetElementCount() , wtTmp)
	end
end

--- Добавляет участника в таблицу участников
local function AddMember(name, oldClass, newClass, oldTabard, newTabard, authority, loyalty, comment, accomplishment)
	local tmp = {}
	tmp.name = name
	tmp.oldClass = oldClass
	tmp.newClass = newClass
	tmp.oldTabard = oldTabard
	tmp.newTabard = newTabard
	tmp.authority = authority
	tmp.authorityWithout = authority
	if newTabard=="ENUM_TabardType_Champion" then
		tmp.authorityWithout = math.round(authority / 2, 0.0)
	elseif newTabard=="ENUM_TabardType_Common" then
		tmp.authorityWithout = math.round(authority / 1.5, 0.0)
	elseif newTabard=="ENUM_TabardType_BannerTier1" then
		tmp.authorityWithout = math.round(authority / 2, 0.0)
	elseif newTabard=="ENUM_TabardType_BannerTier2" then
		tmp.authorityWithout = math.round(authority / 2, 0.0)
	elseif newTabard=="ENUM_TabardType_BannerTier3" then
		tmp.authorityWithout = math.round(authority / 2, 0.0)
	end
	tmp.loyalty = loyalty
	tmp.comment = comment
	tmp.profit = accomplishment or 0
	table.insert(membersTable, tmp)
end

--- Преобразование html тегов и вставка текста из ресурсных файлов и вывод строки как string
---@param wString WString локализуемая строка
---@return string
local function WStringToText(wString)
	if apitype(wString) ~= "WString" then return "" end
	local decodeWS = fromWS
	local localeName = decodeWS(wString)
	if localeName:find("<") then -- оптимизация: ищем символ открывающий тег
		localeName = decodeWS(common.CreateValuedText({ format = wString }):ToWString())
	end
	return localeName
end

--- Перебор массива и передача нужной информации для создания списка
---@param params table таблица достижений участника (profit)
---@return number
local function ProfitGet(params)
	if params then
		local l_WStringToText = WStringToText
		for _, val in pairs(params) do
			local curInfo = val.key:GetInfo()
			local profitName = l_WStringToText(curInfo.name)
			-- local profitName = userMods.FromWString( curInfo.name )
			-- local nameSys = curInfo.sysName
			-- local sd = curInfo.category:GetInfo()
			-- local nameSD = WStringToText( sd.name )
			-- LogInfo( "profitName=", profitName, "; nameSys=", nameSys, "; nameSD=", nameSD )
			--[[
			if nameSys == "MWResourcePvP" or profitName == "Слава" then
				LogInfo( "nameSys=", nameSys, "; totalProfit=", val.value.totalProfit )
				return val.value.totalProfit or 0
			end
			--]]
			if profitName == "Символы свершения" then
				-- LogInfo( "totalProfit=", val.value.totalProfit )
				return val.value.totalProfit or 0
			end
		end
	end
	return 0
end

--- Функция сортировки массива участников гильдии по профиту, известности, авторитету
---@param first ApiTable_guildGetMemberInfo
---@param second ApiTable_guildGetMemberInfo
---@return boolean
local function CheckpointSort(first, second)
	if first and second then
		if first.accomplishment ~= second.accomplishment then
			return first.accomplishment > second.accomplishment
		end
		local firstFame = first.fame or 0
		local secondFame = second.fame or 0
		if firstFame ~= secondFame then
			return firstFame > secondFame
		end
		local firstAuthority = first.authority or 0
		local secondAuthority = second.authority or 0
		if firstAuthority ~= secondAuthority then
			return firstAuthority > secondAuthority
		end
	end
	return false
end

--- Рассчитывает таблицу участников
---@param i number firstCheckpoint index
---@param j number secondCheckpoint index
local function Calc(i, j)
	membersTable = {}
	local firstCheckpoint, secondCheckpoint = table.clone(checkpoints[i].check), table.clone(checkpoints[j].check)
	local firstFlag, secondFlag = {}, {}
	local l_AddMember = AddMember
	local l_fromWS = fromWS
	local guildMaxLevel = isGuildMaxLevel
	local l_ProfitGet = ProfitGet
	local l_GetDateString = GetDateString
	-- Кэшируем расчёт символов свершения
	for _, v in ipairs(firstCheckpoint) do
		v.accomplishment = l_ProfitGet(v.profit)
	end
	for _, v in ipairs(secondCheckpoint) do
		v.accomplishment = l_ProfitGet(v.profit)
	end
	-- 1 проход: Совпадение по именам
	for _, v1 in ipairs(firstCheckpoint) do
		local firstName = l_fromWS(v1.name)
		for _, v2 in ipairs(secondCheckpoint) do
			local secondName = l_fromWS(v2.name)
			if firstName == secondName and l_GetDateString(v1.joinTime) == l_GetDateString(v2.joinTime) and v1.fame <= v2.fame and v1.authority <= v2.authority and v1.accomplishment <= v2.accomplishment then
				l_AddMember(v1.name, v1.sysClassName, v2.sysClassName, v1.sysTabardType, v2.sysTabardType, guildMaxLevel and (v2.fame - v1.fame) or (v2.authority - v1.authority), v2.loyalty - v1.loyalty, "", v2.accomplishment - v1.accomplishment)
				firstFlag[firstName] = true
				secondFlag[secondName] = true
				break
			end
		end
	end
	-- 2 проход: Совпадение по всему остальному (переименовались)
	table.sort(firstCheckpoint, CheckpointSort) -- сортируем по профиту, чтобы перебор начинался с тех, у кого его больше
	for _, v1 in ipairs(firstCheckpoint) do
		local firstName = l_fromWS(v1.name)
		if not firstFlag[firstName] then
			for _, v2 in ipairs(secondCheckpoint) do
				local secondName = l_fromWS(v2.name)
				if not secondFlag[secondName] and l_GetDateString(v1.joinTime) == l_GetDateString(v2.joinTime) and v1.fame <= v2.fame and v1.authority <= v2.authority and v1.accomplishment <= v2.accomplishment then  -- добавить ли проверку на fame по аналогии для авторитета для определения ренейма Ворм
					l_AddMember(v2.name, v1.sysClassName, v2.sysClassName, v1.sysTabardType, v2.sysTabardType, guildMaxLevel and (v2.fame - v1.fame) or (v2.authority - v1.authority), v2.loyalty - v1.loyalty, "Ренейм "..firstName, v2.accomplishment - v1.accomplishment)
					firstFlag[firstName] = true
					secondFlag[secondName] = true
					break
				end
			end
		end
	end
	-- Проход по оставшимся в 1 контрольной точке (Покинули гильдию)
	for _,v1 in ipairs(firstCheckpoint) do
		local firstName = l_fromWS(v1.name)
		if not firstFlag[firstName] then
			l_AddMember(v1.name, v1.sysClassName, v1.sysClassName, v1.sysTabardType, "ENUM_TabardType_None", 0, 0, "Покинул гильдию", 0)
			firstFlag[firstName] = true
		end
	end
	-- Проход по оставшимся во 2 контрольной точке (Вступили в гильдию)
	for _,v2 in ipairs(secondCheckpoint) do
		local secondName = l_fromWS(v2.name)
		if not secondFlag[secondName] then
			l_AddMember(v2.name, v2.sysClassName, v2.sysClassName, "ENUM_TabardType_None", v2.sysTabardType, guildMaxLevel and v2.fame or v2.authority, v2.loyalty - 10, "Вступил "..l_GetDateString(v2.joinTime), v2.accomplishment)
			secondFlag[secondName] = true
		end
	end
	DrawMembers()
end

---------------------------------------------------------------------------------
--- Обработчики событий / реакций
---------------------------------------------------------------------------------

--- Команда в чат
local function OnSlash(params)
	local m = fromWS(params.text)
	if m == "/CAlog" then
		LogInfo(json.encode(membersTable))
	end
end

--- Отображение главного окна
local function OnShowBtn()
	local l_wtMainPanel = wtMainPanel
	l_wtMainPanel:Show(not l_wtMainPanel:IsVisible())
end

--- Добавление контрольной точки
local function OnAdd()
	local l_checkpoints = checkpoints
	local members = guild.GetMembers() or {}
	local checkpoint = {}
	for _, v in pairs(members) do
		local memberInfo = guild.GetMemberInfo(v)
		if memberInfo then table.insert(checkpoint, memberInfo) end
	end
	table.insert(l_checkpoints, { dateTime = common.GetLocalDateTime(), check = checkpoint })
	userMods.SetGlobalConfigSection(common.GetAddonName().."Settings", l_checkpoints)
	ReloadCheckpoints()
end

--- Удаление контрольной точки
local function OnDel(params)
	local l_wtList = wtList
	local l_checkpoints = checkpoints
	local wtParent = params.widget:GetParent()
	for i = 0, l_wtList:GetElementCount() - 1 do
		if wtParent:IsEqual(l_wtList:At(i)) then
			table.remove(l_checkpoints, i + 1)
			break
		end
	end
	userMods.SetGlobalConfigSection(common.GetAddonName().."Settings", l_checkpoints)
	ReloadCheckpoints()
end

--- Выбор контрольной точки
local function OnCheck(params)
	local l_wtList = wtList
	local newCheckpoint = -1
	local firstCheckpoint, secondCheckpoint
	local wt = params.widget
	local wtParent = wt:GetParent()
	for i = 0, l_wtList:GetElementCount() - 1 do
		if wtParent:IsEqual(l_wtList:At(i)) then
			if wt:GetVariant() == 0 then
				newCheckpoint = i + 1
				wt:SetVariant(1)
			else
				wt:SetVariant(0)
			end
		end
		if not firstCheckpoint and l_wtList:At(i):GetChildChecked("Check"):GetVariant() == 1 then
			firstCheckpoint = i + 1
		elseif not secondCheckpoint and l_wtList:At(i):GetChildChecked("Check"):GetVariant() == 1 then
			secondCheckpoint = i + 1
		elseif newCheckpoint - 1 == i then
				l_wtList:At(secondCheckpoint - 1):GetChildChecked("Check"):SetVariant(0)
				secondCheckpoint = i + 1
		elseif l_wtList:At(i):GetChildChecked("Check"):GetVariant() == 1 then
			if newCheckpoint == firstCheckpoint then
				l_wtList:At(secondCheckpoint - 1):GetChildChecked("Check"):SetVariant(0)
				secondCheckpoint = i + 1
			else
				l_wtList:At(i):GetChildChecked("Check"):SetVariant(0)
			end
		end
	end
	if firstCheckpoint and secondCheckpoint then
		Calc(firstCheckpoint, secondCheckpoint)
	end
end

--- Сортировать по классу
local function OnClass(params)
	local wtArrow = params.widget:GetChildChecked("Arrow")
	local arrowVariant = wtArrow:GetVariant()
	local newVariant = arrowVariant ~= 1 and 1 or 2 -- сначала по возрастанию
	ResetVariants()
	wtArrow:SetVariant(newVariant)
	DrawMembers(1, newVariant)
end

--- Сортировать по имени
local function OnName(params)
	local wtArrow = params.widget:GetChildChecked("Arrow")
	local arrowVariant = wtArrow:GetVariant()
	local newVariant = arrowVariant ~= 1 and 1 or 2 -- сначала по возрастанию
	ResetVariants()
	wtArrow:SetVariant(newVariant)
	DrawMembers(2, newVariant)
end

--- Сортировать по накидке
local function OnTabard(params)
	local wtArrow = params.widget:GetChildChecked("Arrow")
	local arrowVariant = wtArrow:GetVariant()
	local newVariant = arrowVariant ~= 2 and 2 or 1 -- сначала по убыванию
	ResetVariants()
	wtArrow:SetVariant(newVariant)
	DrawMembers(3, newVariant)
end

--- Сортировать по авторитету/известности
local function OnAuthorityFame(params)
	local wtArrow = params.widget:GetChildChecked("Arrow")
	local arrowVariant = wtArrow:GetVariant()
	local newVariant = arrowVariant ~= 2 and 2 or 1 -- сначала по убыванию
	ResetVariants()
	wtArrow:SetVariant(newVariant)
	DrawMembers(4, newVariant)
end

--- Сортировать по авторитету/известности без накидки
local function OnAuthorityFameWithout(params)
	local wtArrow = params.widget:GetChildChecked("Arrow")
	local arrowVariant = wtArrow:GetVariant()
	local newVariant = arrowVariant ~= 2 and 2 or 1 -- сначала по убыванию
	ResetVariants()
	wtArrow:SetVariant(newVariant)
	DrawMembers(5, newVariant)
end

--- Сортировать по верности
local function OnLoyalty(params)
	local wtArrow = params.widget:GetChildChecked("Arrow")
	local arrowVariant = wtArrow:GetVariant()
	local newVariant = arrowVariant ~= 2 and 2 or 1 -- сначала по убыванию
	ResetVariants()
	wtArrow:SetVariant(newVariant)
	DrawMembers(6, newVariant)
end

--- Сортировать по символам свершения
local function OnFame(params)
	local wtArrow = params.widget:GetChildChecked("Arrow")
	local arrowVariant = wtArrow:GetVariant()
	local newVariant = arrowVariant ~= 2 and 2 or 1 -- сначала по убыванию
	ResetVariants()
	wtArrow:SetVariant(newVariant)
	DrawMembers(7, newVariant)
end

--- Сортировать по комментарию
local function OnNotes(params)
	local wtArrow = params.widget:GetChildChecked("Arrow")
	local arrowVariant = wtArrow:GetVariant()
	local newVariant = arrowVariant ~= 2 and 2 or 1 -- сначала по убыванию
	ResetVariants()
	wtArrow:SetVariant(newVariant)
	DrawMembers(8, newVariant)
end

--- Вывести в лог
local function OnLog()
	LogInfo(json.encode(membersTable))
end

--------------------------------------------------------------------------------
--- INITIALIZATION
--------------------------------------------------------------------------------
local function Init()
	if not guild.IsExist() then
		common.RegisterEventHandler(Init, "EVENT_GUILD_APPEARED")
		return
	end
	local guildMaxLevel = guild.GetProgress().level >= 100
	isGuildMaxLevel = guildMaxLevel
	local lwtMainPanel = wtMainPanel
	if guildMaxLevel then
		lwtMainPanel:GetChildChecked("Authority"):Show(false)
		lwtMainPanel:GetChildChecked("AuthorityWithout"):Show(false)
	else
		lwtMainPanel:GetChildChecked("AuthorityFame"):Show(false)
		lwtMainPanel:GetChildChecked("AuthorityFameWithout"):Show(false)
	end
	local section = userMods.GetGlobalConfigSection(common.GetAddonName().."Settings")
	if section then
	 	checkpoints = section
	end
	ReloadCheckpoints()
	common.RegisterReactionHandler(OnShowBtn, "ShowBtn")
	common.RegisterReactionHandler(OnAdd, "Add")
	common.RegisterReactionHandler(OnLog, "Log")
	common.RegisterReactionHandler(OnDel, "Delete")
	common.RegisterReactionHandler(OnCheck, "Check")

	common.RegisterReactionHandler(OnClass, "Class")
	common.RegisterReactionHandler(OnName, "Name")
	common.RegisterReactionHandler(OnTabard, "Tabard")
	common.RegisterReactionHandler(OnAuthorityFame, "AuthorityFame")
	common.RegisterReactionHandler(OnAuthorityFameWithout, "AuthorityFameWithout")
	common.RegisterReactionHandler(OnLoyalty, "Loyalty")
	common.RegisterReactionHandler(OnFame, "Fame")
	common.RegisterReactionHandler(OnNotes, "Notes")

	common.RegisterEventHandler(OnSlash, "EVENT_UNKNOWN_SLASH_COMMAND")

	local lwtShowBtn = wtShowBtn
	DnD.Init(lwtShowBtn, lwtShowBtn, true)
	DnD.Init(lwtMainPanel, lwtMainPanel, true)
end

if avatar.IsExist() then
	Init()
else
	common.RegisterEventHandler(Init, "EVENT_AVATAR_CREATED")
end
--------------------------------------------------------------------------------