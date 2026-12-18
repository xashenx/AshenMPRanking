-- Accesso ai file tramite ModStorage (Project Zomboid 42.23+).
-- Usa getModStorage():reader/writer/appender; se non e' disponibile o fallisce
-- (es. ID mod non valido, build vecchia) ricade sulle vecchie getFileReader/getFileWriter,
-- cosi' i dati gia' salvati restano leggibili.
AMPR_Storage = AMPR_Storage or {}

local warned = {}
local function warnOnce(key, msg)
    if not warned[key] then
        warned[key] = true
        print("AMPR_Storage: " .. msg)
    end
end

local function getStore()
    if type(getModStorage) ~= "function" then return nil end
    local ok, store = pcall(getModStorage)
    if ok then return store end
    return nil
end

local function cleanName(name)
    -- ModStorage lavora dentro la cartella della mod: niente "/" iniziale
    return (string.gsub(name, "^[/\\]+", ""))
end

-- Restituisce un reader oppure nil se il file non esiste.
-- create=true: se il file non esiste lo crea vuoto e lo riapre.
function AMPR_Storage.reader(name, create)
    local clean = cleanName(name)
    local store = getStore()
    if store then
        local ok, r = pcall(function() return store:reader(clean) end)
        if ok and r then return r end
        if create then
            local okw, w = pcall(function() return store:writer(clean) end)
            if okw and w then
                w:close()
                local ok2, r2 = pcall(function() return store:reader(clean) end)
                if ok2 and r2 then return r2 end
            end
        end
    end
    -- fallback legacy (legge anche i dati salvati prima di 42.23)
    if type(getFileReader) == "function" then
        local ok, r = pcall(getFileReader, name, create == true)
        if ok and r then return r end
    end
    return nil
end

-- Restituisce un writer (sovrascrive) o, con append=true, un appender.
-- Se tutto fallisce restituisce un oggetto "vuoto" per non far crashare il chiamante.
function AMPR_Storage.writer(name, append)
    local clean = cleanName(name)
    local store = getStore()
    if store then
        local ok, w = pcall(function()
            if append then return store:appender(clean) end
            return store:writer(clean)
        end)
        if ok and w then return w end
        warnOnce("ms_" .. clean, "ModStorage non ha aperto '" .. clean .. "', uso il metodo legacy")
    end
    if type(getFileWriter) == "function" then
        local ok, w = pcall(getFileWriter, name, true, append == true)
        if ok and w then return w end
    end
    warnOnce("fail_" .. clean, "impossibile scrivere '" .. clean .. "'")
    return { write = function() end, writeln = function() end, close = function() end }
end
