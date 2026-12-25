-- Helpers for the touchscreens of the Nadir capsule

-- MAS works out every page all the time, also those nobody sees, so the slow parts first ask if a screen shows their page
local screens = {}

local function shown(page)
	for screen in pairs(screens) do
		if fc.GetPersistentExists(screen) > 0 and fc.GetPersistent(screen) == page then
			return true
		end
	end
	return false
end

-- Pages with slow parts, numbered. They only work while their screen shows them
local live = {
	NADIR_MFD_ORBIT_ASTRO = 1, NADIR_MFD_SYSTEMS_VIEW = 2, NADIR_MFD_SYSTEMS_LOG = 3, NADIR_MFD_CONTROL_KOS = 4, NADIR_MFD_CONTROL_MECHJEB = 5,
	NADIR_MFD_LAND_TRACK = 6, NADIR_MFD_FLIGHT_ASCENT = 7, NADIR_MFD_DOCK = 8, NADIR_MFD_CAMERA = 9
}

local function show(screen, page)
	fc.SetPersistent(screen .. "-Live", live[page] or 0)
	fc.SetPersistent(screen, page)
	return 1
end

-- Remembers the last page that was open in each tab of each screen
function NadirOpen(screen, tab, first)
	local page = first
	if fc.GetPersistentExists(screen .. "-" .. tab) > 0 then
		page = fc.GetPersistent(screen .. "-" .. tab)
	end
	return show(screen, page)
end

function NadirShow(screen, tab, page)
	fc.SetPersistent(screen .. "-" .. tab, page)
	return show(screen, page)
end

-- Moves a list by some rows without leaving its ends
function NadirScroll(name, step, count, rows)
	local last = math.max(0, count - rows)
	fc.SetPersistent(name, math.min(last, math.max(0, fc.GetPersistentAsNumber(name) + step)))
	return 1
end

-- Where a direction shows on the attitude ball: -1 to 1, right and up. Pitch and yaw are seen from the nose, and MAS counts pitch downwards
local function onBall(pitch, yaw)
	local p, y = math.rad(pitch), math.rad(yaw)
	local h = 1 / math.sqrt(1 + (math.cos(y) * math.tan(p)) ^ 2)
	return h, p, y
end

function NadirBallX(pitch, yaw)
	local h, p, y = onBall(pitch, yaw)
	return h * math.sin(y)
end

function NadirBallY(pitch, yaw)
	local h, p, y = onBall(pitch, yaw)
	return -h * math.abs(math.cos(y)) * math.tan(p)
end

-- How the capsule's own cameras are turned: where their right, top and front point, as right, windows and nose
local turned = {
	["Docking Port"] = { { 1, 0, 0 }, { 0, 1, 0 }, { 0, 0, 1 } },
	["Window"] = { { -1, 0, 0 }, { 0, -0.3402, 0.9403 }, { 0, 0.9403, 0.3402 } },
	["Side Hatch"] = { { 1, 0, 0 }, { 0, -0.9854, 0.1700 }, { 0, -0.1700, -0.9854 } }
}

-- Where a direction shows on a camera's picture: -1 to 1, right and up. 9 when it is out of sight, the camera is another ship's or nobody looks
function NadirOnPicture(on, axis, camera, pitch, yaw)
	if on < 1 then
		return 9
	end
	local t = turned[fc.GetCameraName(camera)]
	if not t then
		return 9
	end
	local h, p, y = onBall(pitch, yaw)
	local d = { h * math.sin(y), -h * math.abs(math.cos(y)) * math.tan(p), h * math.cos(y) }
	local v = {}
	for i = 1, 3 do
		v[i] = d[1] * t[i][1] + d[2] * t[i][2] + d[3] * t[i][3]
	end
	local pan, tilt = math.rad(fc.GetPan(camera)), math.rad(fc.GetTilt(camera))
	local x, z = v[1] * math.cos(pan) - v[3] * math.sin(pan), v[1] * math.sin(pan) + v[3] * math.cos(pan)
	local up, front = v[2] * math.cos(tilt) - z * math.sin(tilt), v[2] * math.sin(tilt) + z * math.cos(tilt)
	if front < 0.05 then
		return 9
	end
	return (axis == "x" and x or up) / front / math.tan(math.rad(fc.GetFoV(camera)) / 2)
end

-- Places on the orbit plot. MAS puts the periapsis on the left and scales the plot to the biggest orbit
local plot = { time = -1 }

local function anomaly(dt, ecc, period, toPe)
	local m = 2 * math.pi * (((dt - toPe) / period) % 1)
	local e = m
	for i = 1, 12 do
		e = e - (e - ecc * math.sin(e) - m) / (1 - ecc * math.cos(e))
	end
	return 2 * math.atan2(math.sqrt(1 + ecc) * math.sin(e / 2), math.sqrt(1 - ecc) * math.cos(e / 2))
end

local function minor(a, e)
	return a * math.sqrt(1 - e * e)
end

-- Finds a free place next to its mark for the word of every mark, so that no word covers another one
local words = { { "ap", 2 }, { "pe", 2 }, { "an", 2 }, { "dn", 2 }, { "soi", 4 }, { "near", 7 } }
local marks = { ap = 26, pe = 26, an = 36, dn = 36, soi = 36, near = 36, target = 52, node = 60, ship = 44 }

local function placeWords(half)
	local placed = {}
	for name, size in pairs(marks) do
		local x, y = plot[name .. "x"], plot[name .. "y"]
		if x then
			table.insert(placed, { x - size / 2, y - size / 2, size, size })
		end
	end
	local function free(x, y, w)
		if x < -half - 20 or x + w > half + 20 or y < -half or y + 26 > half then
			return false
		end
		for _, p in ipairs(placed) do
			if x < p[1] + p[3] + 2 and p[1] < x + w + 2 and y < p[2] + p[4] and p[2] < y + 26 then
				return false
			end
		end
		return true
	end
	for _, word in ipairs(words) do
		local name, w = word[1], word[2] * 13
		local x, y = plot[name .. "x"], plot[name .. "y"]
		if x and x < 5000 then
			for i = 0, 100 do
				local side, row = i % 4, math.floor(i / 4) * 26
				local out = marks[name] / 2 + 3
				local px = side % 2 == 0 and x + out or x - out - w
				local py = side < 2 and y - 26 - row or y + row
				if free(px, py, w) then
					plot[name .. "lx"], plot[name .. "ly"] = px, py
					table.insert(placed, { px, py, w, 26 })
					break
				end
			end
		end
	end
end

local function newPlot(half)
	plot = { time = fc.UT() }
	local a, e = fc.SemiMajorAxis(), fc.Eccentricity()
	if e >= 1 or a <= 0 then
		return
	end
	half = half / 1.01
	local body = fc.CurrentBodyIndex()
	local radius = fc.BodyRadius(body)
	local top = radius + fc.AtmosphereTop()
	local scale = math.min(half / a, half / top, half / (top + a * e))
	if fc.TargetType() > 0 and fc.TargetSameSoI() > 0 and fc.TargetEccentricity() < 1 then
		scale = math.min(scale, half / fc.TargetSMA())
	end
	if fc.ManeuverNodeExists() > 0 and fc.ManeuverNodeEcc() < 1 then
		scale = math.min(scale, half / (radius + (fc.ManeuverNodeAp() + fc.ManeuverNodePe()) / 2))
	end
	local period, toPe = fc.OrbitPeriod(), fc.TimeToPe()
	local function put(name, angle, r)
		local x, y = -a * e * scale - r * scale * math.cos(angle), r * scale * math.sin(angle)
		if math.abs(x) <= half + 20 and math.abs(y) <= half + 20 then
			plot[name .. "x"], plot[name .. "y"] = x, y
		end
	end
	local function at(name, dt)
		local ta = anomaly(dt, e, period, toPe)
		put(name, ta, a * (1 - e * e) / (1 + e * math.cos(ta)))
		return ta
	end
	plot.scale = scale
	plot.shift = -a * e * scale
	local ta = at("ship", 0)
	at("pe", toPe)
	at("ap", fc.TimeToAp())
	if fc.ManeuverNodeExists() > 0 then
		at("node", -fc.ManeuverNodeTime())
	end
	if fc.TargetType() > 0 and fc.TargetSameSoI() > 0 then
		at("an", fc.TimeToANTarget())
		at("dn", fc.TimeToDNTarget())
		at("near", fc.TargetClosestApproachTime())
		put("target", ta + math.rad(transfer.CurrentPhaseAngle()), radius + fc.TargetAltitude())
	else
		at("an", fc.TimeToANEq())
		at("dn", fc.TimeToDNEq())
	end
	if fc.TimeToSoI() > 0 then
		at("soi", fc.TimeToSoI())
	end
	placeWords(half)
end

function NadirPlot(what, half)
	local now = fc.UT()
	if math.abs(now - plot.time) > 0.2 then
		plot.time = now
		if shown("NADIR_MFD_ORBIT_PLOT") then
			newPlot(half)
		end
	end
	return plot[what] or 5000
end

-- Changes the planned maneuver, or starts one 5 minutes from now
function NadirNode(prograde, normal, radial, time)
	if fc.ManeuverNodeExists() > 0 then
		return fc.AddManeuverNode(fc.ManeuverNodeDVPrograde() + prograde, fc.ManeuverNodeDVNormal() + normal, fc.ManeuverNodeDVRadial() + radial, fc.UT() - fc.ManeuverNodeTime() + time)
	end
	return fc.AddManeuverNode(prograde, normal, radial, fc.UT() + 300 + time)
end

-- Ten saved positions, kept with the ship. Without a number the first free one is used
function NadirMark(slot, latitude, longitude)
	slot = math.floor(slot)
	fc.SetPersistent("Nadir_MarkLat" .. slot, latitude)
	fc.SetPersistent("Nadir_MarkLon" .. slot, longitude)
	fc.SetPersistent("Nadir_MarkSet" .. slot, 1)
	return 1
end

function NadirSave(latitude, longitude)
	for i = 0, 9 do
		if fc.GetPersistentAsNumber("Nadir_MarkSet" .. i) < 1 then
			return NadirMark(i, latitude, longitude)
		end
	end
	return NadirMark(9, latitude, longitude)
end

-- Steers the capsule's own direction hold
function NadirHold(reference)
	return fc.EngageAttitudePilot(reference, fc.GetPersistentAsNumber("Nadir_HoldHeading"), fc.GetPersistentAsNumber("Nadir_HoldPitch"), fc.GetPersistentAsNumber("Nadir_HoldRoll"))
end

-- Automatic ascent with MechJeb
function NadirLaunch(altitude, inclination)
	mechjeb.SetDesiredLaunchAltitude(altitude * 1000)
	mechjeb.SetDesiredLaunchInclination(inclination)
	return mechjeb.ToggleAscentAutopilot()
end

-- The Land tab opens on Descent while the capsule comes down and on Site while it stays in orbit
function NadirOpenLand(screen)
	local descent, site = "NADIR_MFD_LAND", "NADIR_MFD_LAND_SITE"
	local down = fc.VesselSituation() < 5 and (fc.VerticalSpeed() < 0 or fc.VesselLanded() > 0)
	local page = down and descent or site
	if fc.GetPersistentExists(screen .. "-LAND") > 0 then
		local last = fc.GetPersistent(screen .. "-LAND")
		if last ~= descent and last ~= site then
			page = last
		end
	end
	return show(screen, page)
end

-- The ground ahead in 16 steps, as a share of the height of the picture. Measured twice a second
local ground = { time = -1, range = 0, h = {} }

local function newGround(range)
	ground.time, ground.range = fc.UT(), range
	local low, high, heights = 1e9, -1e9, {}
	local bearing, ship = fc.HeadingPrograde(), fc.Altitude()
	for i = 0, 16 do
		local h = nav.TerrainHeight(range * i / 16, bearing)
		heights[i] = h
		low, high = math.min(low, h), math.max(high, h)
	end
	local top = math.max(high, math.min(ship, low + range / 2))
	local tall = math.max(50, top - low)
	low = low - tall * 0.1
	tall = tall * 1.25
	for i = 0, 16 do
		ground.h[i] = (heights[i] - low) / tall
	end
	ground.low, ground.high = low, low + tall
	ground.sea = -low / tall
	ground.ship = (ship - low) / tall
	local fall = range / math.max(0.1, fc.HorizontalSpeed()) * fc.VerticalSpeed() / tall
	local reach = 1
	if ground.ship + fall < 0 then
		reach = ground.ship / -fall
	end
	ground.pathx, ground.pathy = reach, ground.ship + fall * reach
end

function NadirGround(what, range)
	if range ~= ground.range or math.abs(fc.UT() - ground.time) > 0.5 then
		ground.time, ground.range = fc.UT(), range
		if shown("NADIR_MFD_LAND_TERRAIN") then
			newGround(range)
		end
	end
	return ground[what] or ground.h[what] or 0
end

-- Points the waypoint at the next ground station
function NadirStation()
	local n = (fc.GetPersistentAsNumber("Nadir_Station") + 1) % math.max(1, fc.GroundStationCount())
	fc.SetPersistent("Nadir_Station", n)
	return nav.SetWaypointToGroundStation(n)
end

function NadirMarkAt(what, slot)
	return fc.GetPersistentAsNumber("Nadir_Mark" .. what .. math.floor(slot))
end

function NadirForget(slot)
	fc.SetPersistent("Nadir_MarkSet" .. math.floor(slot), 0)
	return 1
end

function NadirCameraMode(camera)
	fc.SetCameraMode(camera, (fc.GetCameraMode(camera) + 1) % math.max(1, fc.GetCameraModeCount(camera)))
	return 1
end

-- Science: every experiment that hasn't run yet, one of each kind
function NadirRunAll()
	for i = 0, fc.ScienceTypeTotal() - 1 do
		if fc.DuplicateScienceType(i) < 1 then
			fc.RunAvailableExperiment(i)
		end
	end
	return 1
end

function NadirSendAll(antenna)
	for i = 0, fc.ExperimentTotal() - 1 do
		if fc.ExperimentStatus(i) > 0 then
			fc.TransmitExperiment(antenna, i)
		end
	end
	return 1
end

-- MechJeb autopilots. MAS can only steer MechJeb up to 2.14, newer ones are used through their own menu page
function NadirMechJeb(screen, what)
	if mechjeb.Available() < 1 then
		return NadirShow(screen, "CONTROL", "NADIR_MFD_CONTROL_MECHJEB")
	elseif what == "Ascent" then
		return NadirLaunch(fc.GetPersistentAsNumber("Nadir_LaunchAlt"), fc.GetPersistentAsNumber("Nadir_LaunchInc"))
	elseif what == "Landing" then
		return mechjeb.ToggleLandingAutopilot()
	elseif what == "Computer" then
		return mechjeb.ToggleLandingComputer()
	elseif what == "Docking" then
		return mechjeb.ToggleDockingAutopilot()
	elseif what == "Rendezvous" then
		return mechjeb.ToggleRendezvousAutopilot()
	end
	return mechjeb.ToggleManeuverNodeExecutor()
end

-- Changes the heading, pitch or roll the autopilot holds. It obeys at once when it is already flying
function NadirHoldTurn(what, step, low, high)
	fc.AddPersistentClamped("Nadir_Hold" .. what, step, low, high)
	if fc.GetAttitudePilotActive() > 0 then
		return NadirHold(fc.GetAttitudeReference())
	end
	return 1
end

-- Black screen, and back to the switches
function NadirSleep(screen)
	return show(screen, "NADIR_MFD_STANDBY")
end

-- Stopwatch: keeps the moment it started and the seconds counted before the last stop
function NadirWatch(what)
	local running = fc.GetPersistentAsNumber("Nadir_WatchOn") > 0
	local counted = fc.GetPersistentAsNumber("Nadir_WatchSum")
	if what == "Time" then
		return running and counted + fc.UT() - fc.GetPersistentAsNumber("Nadir_WatchFrom") or counted
	end
	if what == "Reset" then
		fc.SetPersistent("Nadir_WatchSum", 0)
	elseif running then
		fc.SetPersistent("Nadir_WatchSum", counted + fc.UT() - fc.GetPersistentAsNumber("Nadir_WatchFrom"))
	end
	if what == "Toggle" then
		fc.SetPersistent("Nadir_WatchOn", running and 0 or 1)
	end
	fc.SetPersistent("Nadir_WatchFrom", fc.UT())
	return 1
end

-- Countdown of some minutes. It goes on below zero
function NadirCount(what)
	local running = fc.GetPersistentAsNumber("Nadir_CountOn") > 0
	if what == "Time" then
		return running and fc.GetPersistentAsNumber("Nadir_CountTo") - fc.UT() or 60 * fc.GetPersistentAsNumber("Nadir_CountMin")
	end
	fc.SetPersistent("Nadir_CountTo", fc.UT() + 60 * fc.GetPersistentAsNumber("Nadir_CountMin"))
	fc.SetPersistent("Nadir_CountOn", running and 0 or 1)
	return 1
end

-- Kerbal Alarm Clock: an alarm some minutes before an event, or in some minutes from now
function NadirAlarm(name, seconds)
	local early = 60 * fc.GetPersistentAsNumber("Nadir_AlarmLead")
	if name == "Reminder" then
		early = 0
	end
	if seconds - early <= 0 then
		return 0
	end
	fc.SetPersistent("Nadir_AlarmLast", kac.CreateAlarm(name, fc.UT() + seconds - early))
	return 1
end

function NadirAlarmUndo()
	kac.DeleteAlarm(fc.GetPersistent("Nadir_AlarmLast"))
	fc.SetPersistent("Nadir_AlarmLast", "")
	return 1
end

function NadirHoldZero()
	fc.SetPersistent("Nadir_HoldHeading", 0)
	fc.SetPersistent("Nadir_HoldPitch", 0)
	return NadirHoldTurn("Roll", -360, 0, 0)
end

-- Tells the flight computer which converters the Resources page turns on and off
-- kOS's monitor works every frame, also when nobody sees it, so only the middle screen has that page
function NadirSetup(screen, kos)
	screens[screen] = true
	fc.SetPersistent(screen .. "-Kos", kos)
	if kos < 1 then
		for _, name in ipairs({ screen, screen .. "-CONTROL" }) do
			if fc.GetPersistentExists(name) > 0 and fc.GetPersistent(name) == "NADIR_MFD_CONTROL_KOS" then
				fc.SetPersistent(name, "NADIR_MFD_CONTROL")
			end
		end
	end
	if fc.GetPersistentExists(screen) > 0 then
		fc.SetPersistent(screen .. "-Live", live[fc.GetPersistent(screen)] or 0)
	end
	fc.TrackResourceConverter(1, "LiquidFuel")
	fc.TrackResourceConverter(2, "Oxidizer")
	fc.TrackResourceConverter(3, "MonoPropellant")
	return fc.TrackResourceConverter(4, "XenonGas")
end
