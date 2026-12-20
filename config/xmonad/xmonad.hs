{-# LANGUAGE ImportQualifiedPost #-}
{-# LANGUAGE LambdaCase #-}
{-# OPTIONS_GHC -Wno-missing-signatures -Wno-type-defaults #-}

-- Base imports
import Control.Monad (filterM, when)
import Data.List
import Data.Monoid (All (..))

import Data.Ratio
import Network.HostName (getHostName)

-- XMonad core
import XMonad
import XMonad.StackSet qualified as W

-- XMonad configuration
import XMonad.Config.Desktop (desktopLayoutModifiers)

-- XMonad actions
import XMonad.Actions.SpawnOn
import XMonad.Actions.UpdatePointer
import XMonad.Actions.Warp
import XMonad.Actions.DynamicWorkspaceGroups as ADWG

-- XMonad hooks
import XMonad.Hooks.DynamicLog
import XMonad.Hooks.EwmhDesktops
import XMonad.Hooks.InsertPosition
import XMonad.Hooks.ManageDocks
import XMonad.Hooks.ManageHelpers
import XMonad.Hooks.SetWMName
import XMonad.Hooks.StatusBar
import XMonad.Hooks.UrgencyHook

-- XMonad layouts
import XMonad.Layout.GridVariants
import XMonad.Layout.LayoutCombinators hiding ( (|||) )
import XMonad.Layout.Magnifier
import XMonad.Layout.MultiColumns
import XMonad.Layout.NoBorders (noBorders, smartBorders)
import XMonad.Layout.ToggleLayouts
import qualified XMonad.Layout.IndependentScreens as LIS

-- XMonad utilities
import XMonad.Util.EZConfig
import XMonad.Util.Hacks (trayAbovePanelEventHook, trayPaddingXmobarEventHook)
import XMonad.Util.NamedActions
import XMonad.Util.Loggers
import XMonad.Util.NamedScratchpad
import XMonad.Util.Timer
import qualified XMonad.Util.ExtensibleState as XS

-- =============================================================================
-- CONSTANTS
-- =============================================================================

-- Main modifier key
myModMask = mod4Mask

-- Hostnames
hostnameWork = "fwork"

-- Applications
myTerminal = "wezterm"
-- myBrowser = "firefox-developer-edition"
myBrowser = "google-chrome-stable --new-window https://www.google.com"

-- myEmailer = "wezterm start -- neomutt -F /home/fprice/.mutt/muttrc"
myEmailer = "trojita"
myFileManager = "pcmanfm"

-- Creative applications
myDarkTable = "darktable"
myDarkTablePersonalLibrary = "~/Documents/Personal/DarktablePersonal/library.db"
myDarkTableCommercialLibrary = "~/Documents/Personal/DarktableCommercial/library.db"
myInkScape = "inkscape"
myArdour = "ardour9"
myMidiSnoop = "midisnoop"
myEbookViewer = "ebook-viewer"

-- System utilities
mySystemMonitor = "gnome-system-monitor"
myCalculator = "gnome-calculator"
myScanner = "simple-scan"
myRDPClient = "remmina"
myScreenLock = "xscreensaver-command -lock"

-- Scripts and commands
-- Routed through the systemd user service (rather than calling autorandr
-- directly) so this can't race the service's own login-time run: systemd
-- coalesces a start request against an already-running unit instead of
-- spawning a second concurrent autorandr process.
myFixScreens = "systemctl --user start autorandr.service"
-- One half of the AND-gate for display-ready.target (home.nix): marks
-- "XMonad has reached its startup hook" and, only if the other half
-- (autorandr-settled.service, set by autorandr's postswitch hook) is
-- already active, starts the target. See display-ready.target's comment
-- for why this needs to be an AND of both signals rather than either alone.
myNotifyXmonadReady = "systemctl --user start xmonad-ready.service && systemctl --user is-active --quiet autorandr-settled.service && systemctl --user --no-block start display-ready.target; true"
myFixLogitechMouse = "xinput --set-prop 'Logitech M325' 'libinput Accel Speed' -0.4"
mySelectedBackgroundFile = "$HOME/.cache/background-picker/selected-background.txt"
myBackgroundPicker = "background-picker -d \"$(find ~/Documents -type d -name Dropbox -print -quit)/Pictures/SharedBackgrounds/${USER}Backgrounds\" -s \"" ++ mySelectedBackgroundFile ++ "\""
myResetBackground = "rm -f \"" ++ mySelectedBackgroundFile ++ "\" && autorandr --change --force"

-- Colors
myNormalBorderColor = "#dddddd"
myFocusedBorderColor = "#FFB53A"

-- Key prefixes
workspaceFocusKey = "M-d "
workspaceMoveKey = "M-S-d "
appRunKey = "M-a "

-- Screen positions
farLeftScreen = 3
topMiddleScreen = 0
bottomMiddleScreen = 1
farRightScreen = 2

-- Work workspaces
wWorkspaceDisplayPrefix = "W"
wWorkspaceKeyPrefix = Nothing
wDesktops = 3
wDesktopPanes = 3

-- Tamara workspaces
tWorkspaceDisplayPrefix = "TP"
tWorkspaceKeyPrefix = Just "t"
tDesktops = 3
tDesktopPanes = 3

-- Frederick workspaces
fWorkspaceDisplayPrefix = "FP"
fWorkspaceKeyPrefix = Just "f"
fDesktops = 6
fDesktopPanes = 3

-- Utility workspaces
uWorkspaceDisplayPrefix = "U"
uWorkspaceKeyPrefix = Just "u"
uDesktops = 1
uDesktopPanes = 6

-- =============================================================================
-- WORKSPACE MANAGEMENT
-- =============================================================================

-- Derived workspace lists and key bindings
wWorkspaces = workspaceNames wWorkspaceDisplayPrefix wDesktops wDesktopPanes
wWorkspaceKeys = wsKeys wWorkspaceKeyPrefix wWorkspaceDisplayPrefix wDesktops wDesktopPanes

tWorkspaces = workspaceNames tWorkspaceDisplayPrefix tDesktops tDesktopPanes
tWorkspaceKeys = wsKeys tWorkspaceKeyPrefix tWorkspaceDisplayPrefix tDesktops tDesktopPanes

fWorkspaces = workspaceNames fWorkspaceDisplayPrefix fDesktops fDesktopPanes
fWorkspaceKeys = wsKeys fWorkspaceKeyPrefix fWorkspaceDisplayPrefix fDesktops fDesktopPanes

uWorkspaces = workspaceNames uWorkspaceDisplayPrefix uDesktops uDesktopPanes
uWorkspaceKeys = wsKeys uWorkspaceKeyPrefix uWorkspaceDisplayPrefix uDesktops uDesktopPanes

-- Workspace sets by hostname
myExtraWorkspaces hostname | hostnameWork `isPrefixOf` hostname = ["IM", "MAIL", "ADM", "SCRATCH", "ZM", "DOC", "NSP"]
myExtraWorkspaces _ = ["IM", "MAIL", "ADM", "SCRATCH", "ZM", "DOC", "NSP"]

-- daw gets exactly fwork's desktops (W, TP, FP, U and the extras), so the
-- same M-d keys land on the same workspaces on both machines. daw also needs
-- uWorkspaces for the non-fprice.nix UMC404HD services (Non-Mixer-XT,
-- TouchOSC), which doShift to U11/U13 in myManageHook below.
myWorkspaces hostname | hostnameWork `isPrefixOf` hostname || hostname == "daw" = wWorkspaces ++ myExtraWorkspaces hostname ++ tWorkspaces ++ fWorkspaces ++ uWorkspaces
myWorkspaces hostname = fWorkspaces ++ myExtraWorkspaces hostname

-- Workspace navigation helpers
showDesktop :: String -> X ()
showDesktop = windows . W.greedyView

moveFocusedWindowToDesktop :: String -> X ()
moveFocusedWindowToDesktop = windows . W.shift

-- Workspace name/key generation
workspacePanelTuples desktops 1 = [(x, Nothing) | x <- [1 .. desktops]]
workspacePanelTuples desktops desktop_panes = [(x, Just y) | x <- [1 .. desktops], y <- [1 .. desktop_panes]]

workspaceNames workspacePrefix desktops desktop_panes = map (desktopNameFromTuple workspacePrefix) (workspacePanelTuples desktops desktop_panes)

wsKeys workspaceKeyPrefix workspaceWindowPrefix desktops desktop_panes =
    workspaceShowDesktopKeys workspaceKeyPrefix workspaceWindowPrefix desktops desktop_panes
    ++ workspaceMoveFocusedWindowKeys workspaceKeyPrefix workspaceWindowPrefix desktops desktop_panes

workspaceShowDesktopKeys workspaceKeyPrefix workspaceWindowPrefix desktops desktop_panes =
    map (desktopShowDesktopKeymapFromTuple workspaceKeyPrefix workspaceWindowPrefix) (workspacePanelTuples desktops desktop_panes)

workspaceMoveFocusedWindowKeys workspaceKeyPrefix workspaceWindowPrefix desktops desktop_panes =
    map (desktopMoveFocusedKeyFromTuple workspaceKeyPrefix workspaceWindowPrefix) (workspacePanelTuples desktops desktop_panes)

desktopNameFromTuple :: Show a => String -> (a, Maybe a) -> String
desktopNameFromTuple p (x, Nothing) = p ++ show x
desktopNameFromTuple p (x, Just y) = p ++ show x ++ show y

fixPrefix = maybe "" (++ " ")

desktopKeyMapFromTuple p (x, Nothing) = fixPrefix p ++ show x
desktopKeyMapFromTuple p (x, Just y) = fixPrefix p ++ show x ++ " " ++ show y

desktopShowDesktopKeymapFromTuple workspaceKeyPrefix workspaceWindowPrefix t =
    let ws = desktopNameFromTuple workspaceWindowPrefix t
    in (workspaceFocusKey ++ desktopKeyMapFromTuple workspaceKeyPrefix t, addName ("Focus " ++ ws) $ showDesktop ws)

desktopMoveFocusedKeyFromTuple workspaceKeyPrefix workspaceWindowPrefix t =
    let ws = desktopNameFromTuple workspaceWindowPrefix t
    in (workspaceMoveKey ++ desktopKeyMapFromTuple workspaceKeyPrefix t, addName ("Move to " ++ ws) $ moveFocusedWindowToDesktop ws)

-- =============================================================================
-- WORKSPACE GROUPS
-- =============================================================================

setupWorkspaceGroups hostname | hostnameWork `isPrefixOf` hostname = do
    ADWG.addRawWSGroup "Work1"      [(farLeftScreen, "W21"),(topMiddleScreen, "W13"),(bottomMiddleScreen,"W12"),(farRightScreen,"W11")]
    ADWG.addRawWSGroup "Work2"      [(bottomMiddleScreen, "W4"),(farRightScreen, "W3")]
    ADWG.addRawWSGroup "Work3"      [(bottomMiddleScreen, "W6"),(farRightScreen, "W5")]

    ADWG.addRawWSGroup "StandardUtility1"  [(farLeftScreen, "U14"),(farRightScreen,"U12"),(bottomMiddleScreen,"U11"),(topMiddleScreen, "U13")]

    ADWG.addRawWSGroup "StandardFrederick1"  [(farLeftScreen, "FP21"),(topMiddleScreen, "FP11"),(farRightScreen,"FP13"),(bottomMiddleScreen,"FP12")]
    ADWG.addRawWSGroup "Frederick1"  [(farLeftScreen, "FP21"),(topMiddleScreen, "FP11"),(farRightScreen,"FP13"),(bottomMiddleScreen,"FP12")]
    ADWG.addRawWSGroup "Frederick2" [(bottomMiddleScreen, "FP21"),(farRightScreen, "FP22")]
    ADWG.addRawWSGroup "Frederick3" [(bottomMiddleScreen, "FP31"),(farRightScreen, "FP32")]

    ADWG.addRawWSGroup "Tamara1"  [(farLeftScreen, "FP21"),(topMiddleScreen, "TP11"),(farRightScreen,"TP13"),(bottomMiddleScreen,"TP12")]

    ADWG.addRawWSGroup "Messaging"  [(topMiddleScreen, "IM"), (bottomMiddleScreen, "MAIL")]

    ADWG.addRawWSGroup "StandardWork3"  [(farLeftScreen, "IM"),(bottomMiddleScreen,"MAIL"),(farRightScreen,"W11")]
    ADWG.addRawWSGroup "StandardWork4"  [(farLeftScreen, "MAIL"),(bottomMiddleScreen, "U14"),(farRightScreen,"FP11"),(topMiddleScreen,"ADM")]
    -- 2-screen variant of StandardWork4 (see viewStandardWork4): same two
    -- screen IDs StandardWork4 uses for the top/bottom pair in 4-screen mode,
    -- but that's all there is when only 2 screens are connected (TwoMonitors).
    ADWG.addRawWSGroup "StandardWork4Two"  [(topMiddleScreen,"ADM"),(bottomMiddleScreen,"FP11")]

setupWorkspaceGroups _ = do
    -- ADWG.addRawWSGroup "Work1"      [(bottomMiddleScreen, "W2"),(farRightScreen, "W1")]
    -- ADWG.addRawWSGroup "Work2"      [(bottomMiddleScreen, "W4"),(farRightScreen, "W3")]
    -- ADWG.addRawWSGroup "Work3"      [(bottomMiddleScreen, "W6"),(farRightScreen, "W5")]
    --
    -- ADWG.addRawWSGroup "StandardFrederick1"  [(farLeftScreen, "ADM"),(topMiddleScreen, "MAIL"),(bottomMiddleScreen,"IM"),(farRightScreen,"FP1")]
    -- ADWG.addRawWSGroup "Frederick1"  [(farLeftScreen, "FP4"),(topMiddleScreen, "FP3"),(bottomMiddleScreen,"FP2"),(farRightScreen,"FP1")]
    -- ADWG.addRawWSGroup "Frederick2" [(bottomMiddleScreen, "FP2"),(farRightScreen, "FP3")]
    -- ADWG.addRawWSGroup "Frederick3" [(bottomMiddleScreen, "FP4"),(farRightScreen, "FP5")]

    -- ADWG.addRawWSGroup "Tamara1" [(bottomMiddleScreen, "TP2"),(farRightScreen, "TP1")]
    -- ADWG.addRawWSGroup "Tamara1"  [(farLeftScreen, "TP4"),(topMiddleScreen, "TP3"),(bottomMiddleScreen,"TP2"),(farRightScreen,"TP1")]
    -- ADWG.addRawWSGroup "Tamara2" [(bottomMiddleScreen, "TP5"),(farRightScreen, "TP6")]

    ADWG.addRawWSGroup "Messaging"  [(topMiddleScreen, "IM"), (bottomMiddleScreen, "MAIL")]

    ADWG.addRawWSGroup "StandardWork3"  [(farLeftScreen, "IM"),(bottomMiddleScreen,"MAIL"),(farRightScreen,"W1")]
    ADWG.addRawWSGroup "StandardWork4"  [(farLeftScreen, "ADM"),(topMiddleScreen, "MAIL"),(bottomMiddleScreen,"IM"),(farRightScreen,"W1")]

-- Power keys function - context-aware workspace switching
powerkeys key hostname = do
    numScreens <- LIS.countScreens
    case (numScreens, key) of
        -- 4 Screen Setup
        (4,1) | hostnameWork `isPrefixOf` hostname -> ADWG.viewWSGroup "StandardWork4"
        (4,2) | hostnameWork `isPrefixOf` hostname -> ADWG.viewWSGroup "Messaging"
        (4,3) | hostnameWork `isPrefixOf` hostname -> ADWG.viewWSGroup "Frederick1"
        (4,4) | hostnameWork `isPrefixOf` hostname -> ADWG.viewWSGroup "Tamara1"
        (4,6) | hostnameWork `isPrefixOf` hostname -> ADWG.viewWSGroup "Zoom"
        (4,7) | hostnameWork `isPrefixOf` hostname -> ADWG.viewWSGroup "Zoom2"

        -- 3 Screen Setup
        -- (3,1) | hostnameWork `isPrefixOf` hostname -> ADWG.viewWSGroup "StandardWork3"
        -- (3,2) | hostnameWork `isPrefixOf` hostname -> ADWG.viewWSGroup "Messaging"
        -- (3,3) | hostnameWork `isPrefixOf` hostname -> ADWG.viewWSGroup "Frederick1"
        -- (3,4) | hostnameWork `isPrefixOf` hostname -> ADWG.viewWSGroup "Tamara1"
        -- (3,6) | hostnameWork `isPrefixOf` hostname -> ADWG.viewWSGroup "Zoom"
        -- (3,7) | hostnameWork `isPrefixOf` hostname -> ADWG.viewWSGroup "Zoom2"
        --
        -- -- 2 Screen Setup
        -- (2,1) | hostname == hostnameDAW -> ADWG.viewWSGroup "Frederick1"
        -- (2,2) | hostname == hostnameDAW -> ADWG.viewWSGroup "Frederick2"
        -- (2,3) | hostname == hostnameDAW -> ADWG.viewWSGroup "Frederick3"

        -- Default Screen Setup
        (_,1) | hostnameWork `isPrefixOf` hostname -> showDesktop "W11"
        (_,1) -> showDesktop "FP11"
        (_,2) -> showDesktop "IM"
        (_,3) -> showDesktop "MAIL"
        (_,4) -> showDesktop "ADM"
        (_,5) -> showDesktop "SCRATCH"
        (_,6) -> showDesktop "ZM"
        (_,8) -> showDesktop "NSP"
        _ -> return ()

-- M-s w w: StandardWork4 assumes 4 screens (farLeftScreen/topMiddleScreen/
-- bottomMiddleScreen/farRightScreen all present). With only 2 screens
-- connected (TwoMonitors), farRightScreen/farLeftScreen don't exist, so
-- ADM/MAIL would silently never get placed -- fall back to the 2-screen
-- StandardWork4Two group instead, which only references the two screen IDs
-- that actually exist then.
viewStandardWork4 :: X ()
viewStandardWork4 = do
    numScreens <- LIS.countScreens
    case numScreens of
        2 -> ADWG.viewWSGroup "StandardWork4Two"
        _ -> ADWG.viewWSGroup "StandardWork4"

-- Tracks the (ScreenId, Rectangle) pairing last seen by
-- autoViewStandardWork4OnScreenChange. A plugging/unplugging transition can
-- walk through several intermediate rescreens that all report the *same*
-- final screen count but a different ScreenId<->physical-screen pairing
-- along the way (confirmed live: two back-to-back 4-screen checks placed
-- FP11/U14 on swapped screens between them) -- comparing only the count
-- missed that, since the count alone didn't change on the settling events
-- after the first one. Comparing the full pairing re-fires on every one of
-- those intermediate steps, so whichever one turns out to be the last/final
-- one still gets corrected. Nothing means "not observed yet" and
-- deliberately suppresses the first tick after login/restart, so this
-- never fights whatever workspace you're already on when XMonad starts.
newtype LastScreenLayout = LastScreenLayout (Maybe [(ScreenId, Rectangle)]) deriving (Show)

instance ExtensionClass LastScreenLayout where
    initialValue = LastScreenLayout Nothing

-- Reads straight from XMonad's own StackSet (W.screens) rather than
-- LIS.countScreens: countScreens opens a brand new, separate X connection
-- to ask Xinerama directly, which can race a multi-step RandR transition.
-- W.screens is whatever `rescreen` -- triggered by the very ConfigureEvent
-- that's about to invoke this logHook -- just finished writing into the
-- same StackSet, so there's no race to lose.
currentScreenLayout :: X [(ScreenId, Rectangle)]
currentScreenLayout =
    withWindowSet (return . sortOn fst . map (\s -> (W.screen s, screenRect (W.screenDetail s))) . W.screens)

-- Confirmed live via temporary logging (now removed): a single physical
-- monitor change doesn't always mean a single `rescreen`. XMonad's own
-- ConfigureEvent handler re-fired more than once for the *same* final
-- screen geometry, and each firing re-derives screen<->workspace placement
-- from scratch (current workspace keeps screen 0, everything else
-- redistributed in whatever order XMonad's internal screen list happens to
-- hold them that time) -- confirmed by two consecutive firings with
-- identical rects, one correct and the very next one not. Reacting
-- synchronously to the first rect change (what this used to do) just gets
-- silently overwritten by a later same-rect firing, with no further rect
-- change left to react to. So instead: wait a couple of seconds after the
-- *last* observed layout change, then apply once -- any repeat firings
-- for the same transition should be done well within that window.
standardWork4SettleDelay :: Rational
standardWork4SettleDelay = 2

newtype PendingStandardWork4Settle = PendingStandardWork4Settle (Maybe TimerId)

instance ExtensionClass PendingStandardWork4Settle where
    initialValue = PendingStandardWork4Settle Nothing

-- XMonad notices its own screen layout changed (via logHook, which runs
-- after every event) and schedules a delayed re-check -- no autorandr
-- postswitch hook or external xmonadctl call needed, and no dependency on
-- autorandr profile names. Starting a fresh timer on every detected change
-- (rather than only when none is pending) means a burst of repeat firings
-- keeps pushing the deadline out, since only the most-recently-started
-- TimerId is kept and compared against in handleStandardWork4SettleTimer.
autoViewStandardWork4OnScreenChange :: X ()
autoViewStandardWork4OnScreenChange = do
    layout <- currentScreenLayout
    LastScreenLayout lastLayout <- XS.get
    XS.put (LastScreenLayout (Just layout))
    case lastLayout of
        Just old | old /= layout && length layout `elem` [2, 4] -> do
            tid <- startTimer standardWork4SettleDelay
            XS.put (PendingStandardWork4Settle (Just tid))
        _ -> return ()

-- Fires viewStandardWork4 once the settle timer above actually elapses,
-- re-checking the screen count live at that point rather than trusting
-- whatever it was back when the timer was started.
handleStandardWork4SettleTimer :: Event -> X All
handleStandardWork4SettleTimer e = do
    PendingStandardWork4Settle mtid <- XS.get
    case mtid of
        Just tid -> do
            _ <- handleTimer tid e (viewStandardWork4 >> return (Just ()))
            return ()
        Nothing -> return ()
    return (All True)

-- powergroups key = do
--     case key of
--         1 -> ADWG.viewWSGroup "Work1"
--         2 -> ADWG.viewWSGroup "Work2"
--         3 -> ADWG.viewWSGroup "Work3"
--         4 -> ADWG.viewWSGroup "Messaging"
--         5 -> ADWG.viewWSGroup "Zoom"
--         6 -> ADWG.viewWSGroup "Zoom2"
--         7 -> ADWG.viewWSGroup "Tamara1"
--         8 -> ADWG.viewWSGroup "Tamara2"
--         9 -> ADWG.viewWSGroup "Frederick1"
--         10 -> ADWG.viewWSGroup "Frederick2"

-- =============================================================================
-- LAYOUTS
-- =============================================================================

myLayouts = toggleLayouts (noBorders Full) (smartBorders (multiColumn ||| mainGrid ||| magnifyLayout mainGrid ||| churchSetup ))
  where
    magnifyLayout = magnifiercz 1.4

    orientation = XMonad.Layout.GridVariants.L
    masterRows = 2
    masterColumns = 2
    masterPortion = 2 / 3
    slaveAspectRatio = 16 / 10
    resizeIncrement = 5 / 100

    mainGrid = SplitGrid orientation masterRows masterColumns masterPortion slaveAspectRatio resizeIncrement
    multiColumn = multiCol [1] 1 0.01 (-0.5)
    tall = Tall 1 (10/100) (80/100)
    churchSetup = (tall ****|* tall) ****/* tall

-- =============================================================================
-- MANAGE HOOKS
-- =============================================================================

myManageHook :: ManageHook
myManageHook =
    composeAll
        [ manageSpawn
        , manageDocks
        , customInsertPosition
        , className =? "stalonetray" --> doIgnore
        , className =? "simple-scan" --> doSink
        , className =? "zoom" --> doShift "ZM"
        -- Session-restored Chrome windows carry their last _NET_WM_DESKTOP;
        -- honor it instead of letting them land on the current workspace.
        , className =? "Google-chrome" --> shiftToHinted
        -- Started by a systemd --user service (before XMonad), not spawnOn,
        -- so it's pinned to the same desktop Carla used via its WM_CLASS
        -- instead of at spawn time.
        , className =? "Non-Mixer-XT" --> doShift "U11"
        -- Started by a systemd --user service (before XMonad), not spawnOn.
        , className =? "TouchOSC" --> doShift "U13"
        -- Started by a systemd --user service (before XMonad), not spawnOn.
        , className =? "Guitarix" --> doShift "U11"
        -- Started by a systemd --user service (before XMonad), not spawnOn.
        , className =? "neovide" --> doShift "ADM"
        -- Obsidian's WM_CLASS class is "md.obsidian.Obsidian", not "Obsidian"
        -- (reverse-domain style id), confirmed via xprop. No longer started
        -- as a service (see neovide.nix), but still pinned to ADM if run
        -- manually.
        , className =? "md.obsidian.Obsidian" --> doShift "ADM"
        -- Started by a systemd --user service (before XMonad), not spawnOn.
        , className =? "qpwgraph" --> doShift "U12"
        -- Started by a systemd --user service (before XMonad), not spawnOn.
        , className =? "MIDI Staff Trainer" --> doShift "U14"
        -- , className =? "Gimp" --> doFloat
        , className =? "meteo-qt" --> doFloat
        , className =? "discord" --> doShift "IM"
        , className =? "Slack" --> doShift "IM"
        , className =? "thunderbird" --> doShift "MAIL"
        , className =? "darktable" --> doSink
        , stringProperty "WM_WINDOW_ROLE" =? "GtkFileChooserDialog" --> doSink
        , isDialog --> doFloat
        ]

-- Custom insertion position logic based on WM_CLASS, WM_TRANSIENT_FOR, and dialog windows
customInsertPosition :: ManageHook
customInsertPosition = do
    w <- ask
    dpy <- liftX $ asks display
    wmClass <- liftX $ io $ do
        wmClassAtom <- internAtom dpy "WM_CLASS" False
        getWindowProperty8 dpy wmClassAtom w
    wmTransientFor <- liftX $ io $ do
        wmTransientForAtom <- internAtom dpy "WM_TRANSIENT_FOR" False
        getWindowProperty32 dpy wmTransientForAtom w
    isDialogWindow <- isDialog
    case (wmClass, wmTransientFor, isDialogWindow) of
        (Just _, Nothing, False) -> insertPosition End Newer
        _ -> idHook

-- Shift a window to the workspace named by its _NET_WM_DESKTOP hint, if any.
shiftToHinted :: ManageHook
shiftToHinted = ask >>= \w -> liftX (hinted w) >>= \case
    Just ws -> doShift ws
    Nothing -> idHook
  where
    hinted w = withDisplay $ \d -> do
      a  <- getAtom "_NET_WM_DESKTOP"
      r  <- io $ getWindowProperty32 d a w
      ws <- asks (workspaces . config)
      pure $ case r of
        Just (n:_) | fromIntegral n < length ws -> Just (ws !! fromIntegral n)
        _                                       -> Nothing

-- manageZoomHook =
--     composeAll $
--         [ (className =? zoomClassName) <&&> shouldFloat <$> title --> doFloat
--         , (className =? zoomClassName) <&&> shouldSink <$> title --> doSink
--         ]
--   where
--     zoomClassName = "zoom"
--     tileTitles =
--         [ "Zoom - Free Account" -- main window
--         , "Zoom - Licensed Account" -- main window
--         , "Zoom" -- meeting window on creation
--         , "Zoom Meeting" -- meeting window shortly after creation
--         , "Zoom Cloud Meetings" -- The window they create after the Zoom meeting closes
--         , "Meeting Chat" -- Meeting chat window
--         ]
--     shouldFloat title = title `notElem` tileTitles
--     shouldSink title = title `elem` tileTitles
--     doSink = (ask >>= doF . W.sink) <+> doF W.swapDown

-- =============================================================================
-- STATUS BAR
-- =============================================================================

newtype HideEmptyWS = HideEmptyWS Bool deriving (Read, Show)

instance ExtensionClass HideEmptyWS where
    initialValue = HideEmptyWS True

toggleHideEmptyWS :: X ()
toggleHideEmptyWS = XS.modify (\(HideEmptyWS b) -> HideEmptyWS (not b))

myXmobarPP :: X PP
myXmobarPP = do
    HideEmptyWS hideEmpty <- XS.get
    return $ def
        { ppSep = magenta " • "
        , ppTitleSanitize = xmobarStrip
        , ppCurrent = wrap " " "" . xmobarBorder "Top" "#8be9fd" 2
        , ppHidden = \ws -> if ws `elem` ["U11", "U12", "U13", "U14"] then "" else lowWhite . wrap " " "" $ ws
        , ppHiddenNoWindows = \ws -> if hideEmpty || ws `elem` ["U11", "U12", "U13", "U14"] then "" else lowWhite . wrap " " "" $ ws
        , ppUrgent = red . wrap (yellow "!") (yellow "!")
        , ppOrder = \case { (ws:l:_) -> [ws, l]; _ -> [] }
        , ppExtras = [logTitles formatFocused formatUnfocused]
        }
  where
    formatFocused = wrap (white "[") (white "]") . magenta . ppWindow
    formatUnfocused = wrap (lowWhite "[") (lowWhite "]") . blue . ppWindow

    ppWindow :: String -> String
    ppWindow = xmobarRaw . (\w -> if null w then "untitled" else w) . shorten 30

    blue, lowWhite, magenta, red, white, yellow :: String -> String
    magenta = xmobarColor "#ff79c6" ""
    blue = xmobarColor "#bd93f9" ""
    white = xmobarColor "#f8f8f2" ""
    yellow = xmobarColor "#f1fa8c" ""
    red = xmobarColor "#ff5555" ""
    lowWhite = xmobarColor "#bbbbbb" ""

-- =============================================================================
-- KEY BINDINGS
-- =============================================================================

spawnKey key desc program = (appRunKey ++ key, addName desc $ spawn program)

workspaceKeys key ws = [(workspaceFocusKey ++ key, addName ("Focus " ++ ws) $ showDesktop ws), (workspaceMoveKey ++ key, addName ("Move to " ++ ws) $ moveFocusedWindowToDesktop ws)]

dynamicScratchPadKeys key scratchPadName = [("M-S-" ++ key, addName ("Assign to scratchpad " ++ scratchPadName) $ withFocused $ toggleDynamicNSP scratchPadName), ("M-" ++ key, addName ("Show scratchpad " ++ scratchPadName) $ dynamicNSPAction scratchPadName)]

dynamicWorkspaceGroupKeys key viewGroup = [("M-" ++ key, addName ("View group " ++ viewGroup) $ ADWG.viewWSGroup viewGroup), ("M-S-" ++ key, addName ("Save group " ++ viewGroup) $ ADWG.addCurrentWSGroup viewGroup)]

viewGroupKeys keys viewGroup = [("M-s " ++ keys, addName ("View group " ++ viewGroup) $ ADWG.viewWSGroup viewGroup)]

-- M-s w w: on fwork, the StandardWork4 group; on every other host (daw),
-- there's no StandardWork4 worth having, so just jump to FP11.
standardWorkKey hostname
    | hostnameWork `isPrefixOf` hostname = [("M-s w w", addName "View group StandardWork4" viewStandardWork4)]
    | otherwise = [("M-s w w", addName "Jump to FP11" $ showDesktop "FP11")]

myCustomKeys hostname =
    [ ("M-p", addName "Run application (dmenu)" $ spawn "dmenu_run")
    , ("M-f", addName "Toggle fullscreen" $ sendMessage ToggleLayout)
    , ("M-S-h", addName "Toggle hide empty workspaces" toggleHideEmptyWS)
    , ("M-S-<Enter>", addName "Open terminal" $ spawn myTerminal)
    , spawnKey "b" "Browser" myBrowser
    , spawnKey "d" "DarkTable (personal)" (myDarkTable ++ " --library " ++ myDarkTablePersonalLibrary)
    , spawnKey "S-d" "DarkTable (commercial)" (myDarkTable ++ " --library " ++ myDarkTableCommercialLibrary)
    , spawnKey "i" "Inkscape" myInkScape
    , spawnKey "e" "Ebook viewer" myEbookViewer
    , spawnKey "f" "File manager" myFileManager
    , spawnKey "p" "System monitor" mySystemMonitor
    , spawnKey "s" "Scanner" myScanner
    , spawnKey "c" "Calculator" myCalculator
    , ("<XF86Calculator>", addName "Calculator" $ spawn myCalculator)
    , ("<XF86PowerOff>",  addName "Shutdown"   $ spawn "systemctl poweroff")
    , ("C-M-'", addName "Screen lock" $ spawn myScreenLock)
    , ("calc", addName "Calculator" $ spawn myCalculator)
    , spawnKey "r" "RDP client" myRDPClient
    , spawnKey "a a" "Ardour DAW" myArdour
    , spawnKey "a m" "MidiSnoop" myMidiSnoop
    , spawnKey "z" "Fix screens" myFixScreens
    , spawnKey "l" "Screen lock" myScreenLock
    , ("M-<F5>", addName "Pick background" $ spawn myBackgroundPicker)
    , ("M-<F4>", addName "Reset background to random" $ spawn myResetBackground)
    , ("<Print>",   addName "Screenshot (select region)" $ spawn "flameshot gui")
    , ("S-<Print>", addName "Screenshot (full screen)"   $ spawn "flameshot full")

    -- Handle powerkeys
    , ("M-1", addName "Power key 1" $ powerkeys 1 hostname)
    , ("M-2", addName "Power key 2" $ powerkeys 2 hostname)
    , ("M-3", addName "Power key 3" $ powerkeys 3 hostname)
    , ("M-4", addName "Power key 4" $ powerkeys 4 hostname)
    , ("M-5", addName "Power key 5" $ powerkeys 5 hostname)

    , ("M-i", addName "Jump to IM" $ showDesktop "IM")
    , ("M-S-f", addName "Jump to FP11" $ showDesktop "FP11")

    -- Handle moves
    , ("M-S-1", addName "Move to W11" $ moveFocusedWindowToDesktop "W11")
    , ("M-S-2", addName "Move to IM" $ moveFocusedWindowToDesktop "IM")
    , ("M-S-3", addName "Move to MAIL" $ moveFocusedWindowToDesktop "MAIL")
    , ("M-S-4", addName "Move to ADM" $ moveFocusedWindowToDesktop "ADM")
    , ("M-S-5", addName "Move to SCRATCH" $ moveFocusedWindowToDesktop "SCRATCH")
    , ("M-S-6", addName "Move to ZM" $ moveFocusedWindowToDesktop "ZM")
    , ("M-S-7", addName "Move to NSP" $ moveFocusedWindowToDesktop "NSP")
    ]

    ++ workspaceKeys "a" "ADM"
    ++ workspaceKeys "i" "IM"
    ++ workspaceKeys "m" "MAIL"
    ++ workspaceKeys "d" "DOC"
    ++ workspaceKeys "s" "SCRATCH"
    ++ workspaceKeys "z" "ZM"
    ++ workspaceKeys "n" "NSP"

    -- Dynamic ScratchPads
    ++ dynamicScratchPadKeys "[" "dyn1"
    ++ dynamicScratchPadKeys "]" "dyn2"

    ++ dynamicWorkspaceGroupKeys "/" "modslash"

    ++ standardWorkKey hostname
    ++ viewGroupKeys "w 1" "Work1"
    ++ viewGroupKeys "w 2" "Work2"
    ++ viewGroupKeys "w 3" "Work3"

    ++ viewGroupKeys "u u" "StandardUtility1"
    ++ viewGroupKeys "u 1" "StandardUtility1"

    ++ viewGroupKeys "f f" "StandardFrederick1"
    ++ viewGroupKeys "f 1" "Frederick1"
    ++ viewGroupKeys "f 2" "Frederick2"
    ++ viewGroupKeys "f 3" "Frederick3"

    ++ viewGroupKeys "t t" "Tamara1"
    ++ viewGroupKeys "t 1" "Tamara1"
    ++ viewGroupKeys "t 2" "Tamara2"

    ++ viewGroupKeys "z z" "Zoom"
    ++ viewGroupKeys "z 1" "Zoom"
    ++ viewGroupKeys "z 2" "Zoom2"

    ++ viewGroupKeys "c" "Messaging"

-- Mouse warp keys
warpMouseKeys =
    [ ("M-C-w", addName "Warp mouse to screen 0" $ warpToScreen 0 (1 % 2) (1 % 2))
    , ("M-C-e", addName "Warp mouse to screen 1" $ warpToScreen 1 (1 % 2) (1 % 2))
    , ("M-C-r", addName "Warp mouse to screen 2" $ warpToScreen 2 (1 % 2) (1 % 2))
    ]

myNewStyleKeys hostname =
    wWorkspaceKeys
        ++ tWorkspaceKeys
        ++ fWorkspaceKeys
        ++ uWorkspaceKeys
        ++ myCustomKeys hostname
        ++ warpMouseKeys

-- =============================================================================
-- STARTUP
-- =============================================================================

myStartupHook hostname = do
    spawn myFixScreens
    setupWorkspaceGroups hostname
    -- Set up two XKB groups: Dvorak (default) and plain US QWERTY.
    -- Group bounce forces XkbStateNotify so xmobar Kbd plugin shows DV immediately.
    spawn "setxkbmap -layout us,us -variant dvorak, && xkb-switch -n && xkb-switch -n && numlockx on"
    spawn myFixLogitechMouse

    -- Host-specific configuration
    if hostnameWork `isPrefixOf` hostname
        then do
            spawnOn "MAIL" myEmailer
            spawnOn "ADM" myBrowser
        else when (hostname == "daw") $ spawnOn "ADM" myBrowser

    setWMName "LG3D"

    -- Last thing in this hook on purpose: every other startup action above
    -- should at least have been issued before this fires, not race ahead
    -- of any of it.
    spawn myNotifyXmonadReady

-- =============================================================================
-- TRAY PADDING
-- =============================================================================

-- xmobar spans the full screen width and stalonetray (top-right, grows
-- leftwards) sits on top of it. Whenever the tray resizes, publish its width
-- as <hspace=N/> in _XMONAD_TRAYPAD; xmobarrc puts %_XMONAD_TRAYPAD% at the
-- right end of its template, so the bar always leaves exactly enough room
-- for however many tray icons there are.
myTrayQuery :: Query Bool
myTrayQuery = className =? "stalonetray"

myTrayEventHook :: Event -> X All
myTrayEventHook =
    trayPaddingXmobarEventHook myTrayQuery "_XMONAD_TRAYPAD"
        <> trayAbovePanelEventHook myTrayQuery myBarQuery
        <> trayAboveBarOnBarEventHook

myBarQuery :: Query Bool
myBarQuery = appName =? "xmobar"

-- trayAbovePanelEventHook only reacts to the *tray* being restacked to the
-- bottom; it misses xmobar mapping (or being raised) on top of a tray that is
-- already running, e.g. when stalonetray's systemd service starts before
-- xmonad spawns xmobar. xmobar then paints its blank tray padding over the
-- icons. Cover that direction too: whenever xmobar maps or is restacked,
-- raise any tray window that now sits below it.
trayAboveBarOnBarEventHook :: Event -> X All
trayAboveBarOnBarEventHook ev = do
    case ev of
        MapNotifyEvent{ev_window = w} -> raiseTraysBelow w
        ConfigureEvent{ev_window = w} -> raiseTraysBelow w
        _ -> pure ()
    mempty
  where
    raiseTraysBelow bar = whenX (runQuery myBarQuery bar) $ withDisplay $ \dpy -> do
        rootw <- asks theRoot
        -- queryTree lists the root's children bottom-to-top.
        (_, _, ws) <- io $ queryTree dpy rootw
        traysBelow <- filterM (runQuery myTrayQuery) (takeWhile (/= bar) ws)
        mapM_ (io . raiseWindow dpy) traysBelow

-- =============================================================================
-- MAIN
-- =============================================================================

main :: IO ()
main = do
    hostname <- getHostName
    xmonad $ withUrgencyHook NoUrgencyHook
        $ setEwmhActivateHook doAskUrgent
        . ewmh
        . ewmhFullscreen
        . setEwmhFullscreenHooks
            (fmap not (className =? "darktable") --> doFullFloat)
            (fmap not (className =? "darktable") --> doSink)
        . docks
        . withEasySB (statusBarProp "xmobar" myXmobarPP) defToggleStrutsKey
        $ createMyConfig hostname

createMyConfig hostname =
    addDescrKeys ((myModMask, xK_F1), xMessage)
        (\c -> mkNamedKeymap c (myNewStyleKeys hostname))
        def
            { terminal = myTerminal
            , modMask = myModMask
            , layoutHook = avoidStruts $ smartBorders $ desktopLayoutModifiers myLayouts
            , manageHook = manageDocks <+> myManageHook
            , startupHook = myStartupHook hostname
            , handleEventHook = handleStandardWork4SettleTimer <> myTrayEventHook
            , normalBorderColor = myNormalBorderColor
            , focusedBorderColor = myFocusedBorderColor
            , workspaces = myWorkspaces hostname
            , logHook = updatePointer (0.5, 0.5) (0, 0) <+> autoViewStandardWork4OnScreenChange
            }
