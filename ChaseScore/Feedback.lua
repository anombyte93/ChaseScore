-- Public alpha feedback stays local. The player copies it to the project page.
local ADDON, HPI = ...
if not (HPI.PUBLIC and HPI.IsForever()) then return end
local window
local MAX_NOTES, MAX_CHARS = 20, 4000

function HPI.FeedbackSave(text)
  if not HPI.db or type(text) ~= "string" then return false end
  text = text:gsub("^%s+", ""):gsub("%s+$", ""):sub(1, MAX_CHARS)
  if text == "" then return false end
  if type(HPI.db.feedback) ~= "table" then HPI.db.feedback = {} end
  local notes = HPI.db.feedback
  notes[#notes + 1] = { text = text, time = HPI.Now(), version = HPI.VERSION }
  while #notes > MAX_NOTES do table.remove(notes, 1) end
  return true
end

local function build()
  local f = CreateFrame("Frame", "ChaseScoreFeedback", UIParent, "BackdropTemplate")
  f:SetSize(490, 350)
  f:SetPoint("CENTER")
  f:SetFrameStrata("DIALOG")
  f:SetClampedToScreen(true)
  f:EnableMouse(true)
  f:SetMovable(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", function(self) self:StartMoving() end)
  f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
  local B = HPI.BOARD
  HPI.UISolid(f:CreateTexture(nil, "BACKGROUND"), B.EDGE):SetAllPoints(f)
  local bg = HPI.UISolid(f:CreateTexture(nil, "BORDER"), B.PANEL)
  bg:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -1)
  bg:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -1, 1)
  local title = HPI.UIText(f, "GameFontNormalLarge")
  title:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -12)
  title:SetText("ChaseScore alpha feedback")
  local intro = HPI.UIText(f, "GameFontHighlightSmall")
  intro:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -40)
  intro:SetText("This is an alpha. Your feedback is welcome!")
  local hint = HPI.UIText(f, "GameFontHighlightSmall")
  hint:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -60)
  hint:SetText("Ctrl+C copies the link. Paste your notes on the CurseForge page.")
  f.url = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
  f.url:SetPoint("TOPLEFT", f, "TOPLEFT", 20, -82)
  f.url:SetSize(450, 24)
  f.url:SetAutoFocus(false)
  f.url:SetText(HPI.FEEDBACK_URL)
  -- Do not disable the EditBox: disabled boxes cannot focus/select for Ctrl+C.
  f.url:SetScript("OnTextChanged", function(self)
    if self:GetText() ~= HPI.FEEDBACK_URL then self:SetText(HPI.FEEDBACK_URL); self:HighlightText() end
  end)
  f.url:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
  f.url:SetScript("OnMouseUp", function(self) self:HighlightText() end)
  f.url:SetScript("OnEscapePressed", function(self) self:ClearFocus(); f:Hide() end)
  local label = HPI.UIText(f, "GameFontNormalSmall")
  label:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -118)
  label:SetText("Your notes (saved locally, last 20; nothing is sent automatically)")
  local scroll = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", f, "TOPLEFT", 20, -140)
  scroll:SetSize(430, 140)
  local area = HPI.UISolid(f:CreateTexture(nil, "BORDER"), { 0.015, 0.015, 0.015, 1 })
  area:SetPoint("TOPLEFT", scroll, "TOPLEFT", -4, 4)
  area:SetPoint("BOTTOMRIGHT", scroll, "BOTTOMRIGHT", 4, -4)
  f.notes = CreateFrame("EditBox", nil, scroll)
  f.notes:SetMultiLine(true)
  f.notes:SetFontObject("ChatFontNormal")
  f.notes:SetWidth(430)
  f.notes:SetHeight(140)
  f.notes:SetAutoFocus(false)
  f.notes:SetMaxLetters(MAX_CHARS)
  f.notes:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  scroll:SetScrollChild(f.notes)
  f.status = HPI.UIText(f, "GameFontHighlightSmall")
  f.status:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 14, 43)
  f.status:SetText("Write a note, save it, then copy it to the page above.")
  f.save = HPI.UIChip(f, "Save notes", 100, 22, function()
    if HPI.FeedbackSave(f.notes:GetText()) then
      f.status:SetText("Saved locally. Select your notes and copy them to CurseForge.")
    else f.status:SetText("Write a note first.") end
  end)
  f.save:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 14, 12)
  local close = HPI.UIChip(f, "Close", 70, 22, function() f:Hide() end)
  close:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -14, 12)
  if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, "ChaseScoreFeedback") end
  f:Hide()
  return f
end

function HPI.FeedbackOpen()
  if not HPI.db or not HPI.CanCompute() then
    HPI.Print("Feedback can be opened after the fight.")
    return nil
  end
  window = window or build()
  local notes = HPI.db.feedback
  local last = type(notes) == "table" and notes[#notes]
  window.notes:SetText(type(last) == "table" and type(last.text) == "string" and last.text or "")
  window.url:SetText(HPI.FEEDBACK_URL)
  window:Show()
  window.url:SetFocus()
  window.url:HighlightText()
  return window
end
HPI.SlashAdd("feedback", HPI.FeedbackOpen, "/cs feedback - write alpha feedback and copy the project link")

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function()
  if type(ChaseScoreCharDB) ~= "table" then ChaseScoreCharDB = {} end
  if not ChaseScoreCharDB.alphaWelcome then
    print("ChaseScore alpha 0.7.0: /cs for the window, /cs feedback to send feedback.")
    ChaseScoreCharDB.alphaWelcome = true
  end
end)
