import Foundation

#if os(macOS)
enum WebDashboardHTML {
    static let page: String = """
    <!DOCTYPE html>
    <html lang="en">
    <head>
      <meta charset="UTF-8" />
      <meta name="viewport" content="width=device-width, initial-scale=1.0" />
      <title>TrenLink · Live BLE Control Center</title>
      <style>
        :root {
          --renfe: #72096A;
          --renfe-dark: #43043E;
          --bg: #0b0d14;
          --panel: #141824;
          --card: #1b2131;
          --border: rgba(255,255,255,0.09);
          --text: #f3f4f8;
          --muted: #9aa3b8;
          --green: #10b981;
          --amber: #f59e0b;
          --red: #ef4444;
          --purple: #a855f7;
        }
        * { box-sizing: border-box; margin: 0; padding: 0; }
        body {
          font-family: -apple-system, BlinkMacSystemFont, "SF Pro Text", "Segoe UI", Roboto, sans-serif;
          background: radial-gradient(circle at 15% 0%, rgba(114,9,106,0.28), transparent 45%), var(--bg);
          color: var(--text);
          min-height: 100vh;
          line-height: 1.4;
        }
        header {
          background: linear-gradient(120deg, var(--renfe-dark), var(--renfe));
          border-bottom: 1px solid rgba(255,255,255,0.14);
          padding: 14px 24px;
          display: flex;
          align-items: center;
          justify-content: space-between;
          gap: 16px;
          flex-wrap: wrap;
        }
        .brand { display: flex; align-items: center; gap: 12px; }
        .brand-badge {
          background: rgba(255,255,255,0.16);
          border: 1px solid rgba(255,255,255,0.25);
          padding: 6px 12px;
          border-radius: 10px;
          font-weight: 800;
          letter-spacing: -0.02em;
          font-size: 16px;
        }
        .brand-sub { font-size: 12px; color: rgba(255,255,255,0.82); }
        .header-actions { display: flex; align-items: center; gap: 10px; flex-wrap: wrap; }
        .ble-pill {
          display: inline-flex; align-items: center; gap: 8px;
          padding: 7px 13px; border-radius: 999px;
          font-size: 12px; font-weight: 700;
          background: rgba(0,0,0,0.28);
          border: 1px solid rgba(255,255,255,0.18);
        }
        .dot { width: 9px; height: 9px; border-radius: 50%; background: var(--amber); }
        .dot.connected { background: #34d399; box-shadow: 0 0 0 4px rgba(52,211,153,0.25); }
        .btn {
          border: none; border-radius: 10px; padding: 9px 14px;
          font-size: 13px; font-weight: 700; cursor: pointer;
          color: white; background: rgba(255,255,255,0.14);
          transition: transform 0.12s ease, background 0.15s ease, box-shadow 0.15s ease;
          display: inline-flex; align-items: center; justify-content: center; gap: 6px;
        }
        .btn:hover { background: rgba(255,255,255,0.22); transform: translateY(-1px); }
        .btn:active { transform: translateY(0); }
        .btn.active { background: #10b981; color: #052e1e; }
        .btn-primary { background: var(--renfe); border: 1px solid rgba(255,255,255,0.22); }
        .btn-primary:hover { background: #8c0c82; }
        .btn-red { background: #dc2626; }
        .btn-red:hover { background: #ef4444; }
        .btn-amber { background: #d97706; }
        .btn-amber:hover { background: #f59e0b; color: #111; }
        .btn-green { background: #059669; }
        .btn-green:hover { background: #10b981; }

        .layout {
          max-width: 1380px;
          margin: 0 auto;
          padding: 20px 24px 40px;
          display: grid;
          grid-template-columns: 1.35fr 0.95fr;
          gap: 22px;
          align-items: start;
        }
        @media (max-width: 1020px) { .layout { grid-template-columns: 1fr; } }

        .deck { display: flex; flex-direction: column; gap: 18px; }
        .panel {
          background: var(--panel);
          border: 1px solid var(--border);
          border-radius: 18px;
          padding: 18px;
          box-shadow: 0 12px 30px rgba(0,0,0,0.26);
        }
        .panel-title {
          font-size: 13px; text-transform: uppercase; letter-spacing: 0.08em;
          color: var(--muted); font-weight: 800; margin-bottom: 12px;
          display: flex; align-items: center; justify-content: space-between;
        }
        .scenarios-grid {
          display: grid; grid-template-columns: repeat(2, minmax(0, 1fr)); gap: 12px;
        }
        @media (max-width: 640px) { .scenarios-grid { grid-template-columns: 1fr; } }
        .scenario-card {
          text-align: left; border-radius: 14px; padding: 14px;
          border: 1px solid var(--border); background: var(--card);
          color: var(--text); cursor: pointer;
          transition: transform 0.14s ease, border-color 0.14s ease, box-shadow 0.14s ease;
        }
        .scenario-card:hover { transform: translateY(-2px); border-color: rgba(255,255,255,0.28); }
        .scenario-card.green { border-left: 4px solid var(--green); }
        .scenario-card.red { border-left: 4px solid var(--red); }
        .scenario-card.amber { border-left: 4px solid var(--amber); }
        .scenario-card.purple { border-left: 4px solid var(--purple); }
        .scenario-tag { font-size: 11px; font-weight: 800; text-transform: uppercase; margin-bottom: 4px; }
        .scenario-card.green .scenario-tag { color: #34d399; }
        .scenario-card.red .scenario-tag { color: #f87171; }
        .scenario-card.amber .scenario-tag { color: #fbbf24; }
        .scenario-card.purple .scenario-tag { color: #c084fc; }
        .scenario-title { font-size: 15px; font-weight: 700; margin-bottom: 3px; }
        .scenario-desc { font-size: 12px; color: var(--muted); }

        .chips { display: flex; flex-wrap: wrap; gap: 8px; margin-bottom: 14px; }
        .chip {
          background: var(--card); border: 1px solid var(--border); color: var(--text);
          padding: 7px 11px; border-radius: 999px; font-size: 12px; font-weight: 600; cursor: pointer;
        }
        .chip:hover { border-color: rgba(255,255,255,0.35); background: #242c41; }

        .form-grid { display: grid; grid-template-columns: 1fr 1fr; gap: 10px; }
        @media (max-width: 640px) { .form-grid { grid-template-columns: 1fr; } }
        label { display: block; font-size: 11px; font-weight: 700; color: var(--muted); margin-bottom: 5px; text-transform: uppercase; }
        input[type="text"], textarea, select {
          width: 100%; background: #0e121c; border: 1px solid var(--border);
          color: var(--text); border-radius: 10px; padding: 9px 11px; font-size: 13px;
          font-family: inherit;
        }
        textarea { resize: vertical; min-height: 62px; }
        .row-end { display: flex; justify-content: flex-end; align-items: center; gap: 10px; margin-top: 12px; flex-wrap: wrap; }

        .line-pills { display: flex; flex-wrap: wrap; gap: 6px; margin-bottom: 14px; }
        .line-pill {
          border: 2px solid transparent; border-radius: 8px; padding: 5px 10px;
          font-size: 12px; font-weight: 800; cursor: pointer;
        }
        .line-pill.selected { border-color: #ffffff; box-shadow: 0 0 0 2px rgba(255,255,255,0.28); }

        .slider-row { margin-bottom: 12px; }
        .slider-head { display: flex; justify-content: space-between; font-size: 12px; font-weight: 700; margin-bottom: 4px; }
        input[type="range"] { width: 100%; accent-color: #c026d3; }

        .toggles { display: flex; flex-wrap: wrap; gap: 8px; margin-bottom: 12px; }
        .toggle-btn {
          background: var(--card); border: 1px solid var(--border); color: var(--muted);
          padding: 7px 12px; border-radius: 10px; font-size: 12px; font-weight: 700; cursor: pointer;
        }
        .toggle-btn.on { background: rgba(168,85,247,0.22); border-color: #c084fc; color: #fff; }

        /* Sticky iPhone Mirror */
        .mirror-col { position: sticky; top: 18px; display: flex; flex-direction: column; gap: 16px; }
        .iphone-shell {
          width: 100%; max-width: 390px; margin: 0 auto;
          background: linear-gradient(180deg, #06070c 0%, #110b19 60%, #090b12 100%);
          border: 4px solid #2b3042; border-radius: 44px;
          padding: 16px 16px 24px;
          box-shadow: 0 24px 60px rgba(0,0,0,0.65);
          position: relative;
        }
        .status-time { text-align: center; margin: 14px 0 18px; }
        .clock { font-size: 56px; font-weight: 700; letter-spacing: -0.04em; line-height: 1; }
        .date-str { font-size: 13px; color: rgba(255,255,255,0.72); margin-bottom: 4px; }

        /* Dynamic Island */
        .di-wrapper { display: flex; justify-content: center; margin-bottom: 8px; }
        .di-compact {
          background: #000; border: 1px solid rgba(255,255,255,0.16);
          border-radius: 999px; padding: 6px 12px;
          display: inline-flex; align-items: center; gap: 10px;
          min-width: 196px; justify-content: space-between;
          box-shadow: 0 8px 24px rgba(0,0,0,0.65);
        }
        .di-badge {
          font-size: 11px; font-weight: 800; padding: 2px 7px; border-radius: 5px;
        }
        .di-right { font-size: 11px; font-weight: 800; font-variant-numeric: tabular-nums; }

        .di-expanded {
          margin-top: 10px; background: #000;
          border: 1px solid rgba(255,255,255,0.18);
          border-radius: 26px; padding: 14px;
        }
        .di-exp-top { display: flex; justify-content: space-between; align-items: center; gap: 8px; margin-bottom: 8px; }
        .di-exp-center { text-align: center; margin: 6px 0 10px; }
        .di-exp-head { font-size: 16px; font-weight: 800; }
        .di-exp-sub { font-size: 11px; color: rgba(255,255,255,0.72); }

        /* Notification Toast inside iPhone Mirror */
        .notif-toast {
          background: rgba(34, 38, 54, 0.94);
          border: 1px solid rgba(255,255,255,0.18);
          border-radius: 18px; padding: 12px; margin-bottom: 12px;
          display: none; animation: slideDown 0.25s ease;
        }
        .notif-toast.visible { display: block; }
        @keyframes slideDown { from { opacity: 0; transform: translateY(-8px); } to { opacity: 1; transform: translateY(0); } }
        .notif-hdr { display: flex; justify-content: space-between; font-size: 11px; color: var(--muted); margin-bottom: 3px; font-weight: 700; }
        .notif-title { font-size: 13px; font-weight: 800; margin-bottom: 2px; }
        .notif-body { font-size: 12px; color: rgba(255,255,255,0.86); }

        /* Lock Screen / AOD Live Activity Card */
        .la-card {
          border-radius: 22px; padding: 14px;
          background: linear-gradient(135deg, #2d0731, #15051c);
          border: 1px solid rgba(255,255,255,0.14);
          transition: background 0.25s ease, border-color 0.25s ease;
        }
        .la-card.green { background: linear-gradient(135deg, #07331c, #041b0f); border-color: rgba(16,185,129,0.45); }
        .la-card.red { background: linear-gradient(135deg, #42070d, #220407); border-color: rgba(239,68,68,0.55); }
        .la-card.amber { background: linear-gradient(135deg, #361e04, #1b0f03); border-color: rgba(245,158,11,0.5); }
        .la-card.aod { background: #000 !important; border-color: rgba(255,255,255,0.22); }
        .la-top { display: flex; align-items: center; justify-content: space-between; gap: 8px; margin-bottom: 10px; }
        .la-dest { font-size: 13px; font-weight: 700; }
        .la-meta { font-size: 10px; color: rgba(255,255,255,0.68); }
        .la-ble {
          font-size: 10px; font-weight: 800; padding: 4px 8px; border-radius: 999px;
          background: rgba(16,185,129,0.24); color: #6ee7b7;
        }
        .la-mid { display: flex; justify-content: space-between; align-items: flex-end; margin-bottom: 10px; gap: 8px; }
        .la-kicker { font-size: 9px; font-weight: 800; color: rgba(255,255,255,0.58); letter-spacing: 0.06em; }
        .la-big { font-size: 19px; font-weight: 800; line-height: 1.15; }
        .la-speed { font-size: 12px; font-weight: 800; padding: 3px 8px; border-radius: 999px; background: rgba(255,255,255,0.15); }
        .progress-track { height: 6px; border-radius: 999px; background: rgba(255,255,255,0.16); position: relative; margin: 10px 0 8px; }
        .progress-fill { height: 100%; border-radius: 999px; background: #c084fc; transition: width 0.25s ease; }
        .la-strip {
          margin-top: 8px; padding: 8px 10px; border-radius: 10px;
          font-size: 11px; font-weight: 700; background: rgba(255,255,255,0.1);
        }
        .la-strip.red { background: rgba(239,68,68,0.28); color: #fecaca; }
        .la-strip.amber { background: rgba(245,158,11,0.25); color: #fde68a; }
        .la-strip.pa { background: #000; border: 1px solid rgba(250,204,21,0.65); color: #fde047; font-size: 13px; }

        .log-box {
          max-height: 190px; overflow-y: auto; font-family: ui-monospace, SFMono-Regular, monospace;
          font-size: 11px; display: flex; flex-direction: column; gap: 6px;
        }
        .log-item { padding: 6px 8px; background: #0e121c; border-radius: 8px; border: 1px solid var(--border); }
        .log-time { color: var(--muted); margin-right: 6px; }
      </style>
    </head>
    <body>
      <header>
        <div class="brand">
          <div class="brand-badge">TrenLink · Control Center</div>
          <div class="brand-sub">Real-time BLE remote for Dynamic Island, Always-On Display & Lock Screen Alerts</div>
        </div>
        <div class="header-actions">
          <div class="ble-pill">
            <span id="bleDot" class="dot"></span>
            <span id="bleStatusText">Waiting for iPhone...</span>
          </div>
          <select id="policySelect" style="width:auto;background:rgba(0,0,0,0.32);border:1px solid rgba(255,255,255,0.25);color:#fff;font-size:12px;font-weight:700;padding:7px 10px;border-radius:10px;" onchange="setPolicy(this.value)">
            <option value="smart">Alerts: Smart (Only if No AOD)</option>
            <option value="always">Alerts: Always Notify</option>
            <option value="never">Alerts: Live Activity Only</option>
          </select>
          <button id="aodPreviewBtn" class="btn" onclick="toggleAODPreview()">Always-On Preview</button>
          <button id="pulseBtn" class="btn" onclick="togglePulse()">Speed Pulse</button>
          <button id="storyBtn" class="btn btn-primary" onclick="toggleStory()">Auto-Story Demo</button>
        </div>
      </header>

      <main class="layout">
        <section class="deck">
          <!-- 1-Click Visual Scenarios -->
          <div class="panel">
            <div class="panel-title">
              <span>1-Click Visual Scenarios (Over BLE)</span>
              <span>Updates Dynamic Island + Lock Screen + Alert</span>
            </div>
            <div class="scenarios-grid">
              <button class="scenario-card green" onclick="triggerScenario('atocha_confirmed')">
                <div class="scenario-tag">Platform Verification · Green</div>
                <div class="scenario-title">This Is Your Train · Track 4</div>
                <div class="scenario-desc">Instant green confirmation for C-4a #27252 at Atocha.</div>
              </button>
              <button class="scenario-card red" onclick="triggerScenario('atocha_track_change')">
                <div class="scenario-tag">Critical Alert · Red</div>
                <div class="scenario-title">Track Change: Move to Platform 6</div>
                <div class="scenario-desc">Wrong train C-3 on Track 4; urgent alert + haptic warning.</div>
              </button>
              <button class="scenario-card amber" onclick="triggerScenario('sol_tunnel_ltv')">
                <div class="scenario-tag">Tunnel Mode · Adif TSR</div>
                <div class="scenario-title">Sol Tunnel · TSR 45 km/h (+4 min)</div>
                <div class="scenario-desc">Zero cellular demo: live speed, door side & TSR explanation.</div>
              </button>
              <button class="scenario-card purple" onclick="triggerScenario('ave_s103')">
                <div class="scenario-tag">High-Speed · AVE S-103</div>
                <div class="scenario-title">AVE 03102 · 162 km/h · Café Open</div>
                <div class="scenario-desc">Madrid → Barcelona Sants with Guadalajara 160 km/h TSR.</div>
              </button>
            </div>
          </div>

          <!-- Instant Lock Screen Notification Launcher -->
          <div class="panel">
            <div class="panel-title">
              <span>Lock Screen Notification Launcher</span>
              <span>Fires push-style banner on locked iPhone</span>
            </div>
            <div class="chips">
              <button class="chip" onclick="quickNotify('Platform 6 Confirmed', 'C-4a to Alcobendas is now boarding at Platform 6.', 'info', 'green', 'TRK 6 ✓')">Boarding Track 6</button>
              <button class="chip" onclick="quickNotify('Urgent Track Change', 'Do not board Track 4. Go to Platform 6 immediately.', 'critical', 'red', 'TRK 6!')">Track Change Alert</button>
              <button class="chip" onclick="quickNotify('Adif TSR Active · 45 km/h', 'Temporary slowdown in Sol Tunnel (+4 min delay).', 'warning', 'amber', 'TSR 45')">Adif TSR Slowdown</button>
              <button class="chip" onclick="quickNotify('Arriving: Nuevos Ministerios', 'Doors open on the right. Metro & C-1/C-2/C-7/C-10.', 'info', 'purple', '1m · 24')">Next Stop Doors Right</button>
              <button class="chip" onclick="quickNotify('Café Bar Open · Car 4', 'Hot drinks and snacks available with no queue.', 'info', 'purple', 'CAFÉ C4')">AVE Café Open</button>
              <button class="chip" onclick="quickNotify('PMR Ramp Ready · Car 3', 'Step-free assistance confirmed at Sol station.', 'info', 'green', 'PMR OK')">Accessibility Ready</button>
            </div>
            <div class="form-grid">
              <div>
                <label>Notification Title</label>
                <input id="notifTitle" type="text" value="Track Change · Platform 6" />
              </div>
              <div>
                <label>Urgency & Island Style</label>
                <select id="notifUrgency">
                  <option value="critical">Critical (Red + Double Haptic)</option>
                  <option value="warning">Advisory (Amber + Warning Haptic)</option>
                  <option value="info">Notice (Renfe Purple)</option>
                </select>
              </div>
            </div>
            <div style="margin-top: 10px;">
              <label>Notification Message</label>
              <textarea id="notifBody">Your C-4a train to Alcobendas-S.S. Reyes has moved to Platform 6 due to traffic reorganization.</textarea>
            </div>
            <div class="row-end">
              <label style="display:inline-flex; align-items:center; gap:6px; margin:0; text-transform:none; font-size:12px; color:var(--text);">
                <input id="notifForceAOD" type="checkbox" checked /> Force alert even on Always-On Display
              </label>
              <label style="display:inline-flex; align-items:center; gap:6px; margin:0; text-transform:none; font-size:12px; color:var(--text);">
                <input id="notifUpdateLA" type="checkbox" checked /> Also update Live Activity
              </label>
              <button class="btn btn-red" onclick="sendCustomNotification()">Send Notification to iPhone</button>
            </div>
          </div>

          <!-- Dynamic Island & Always-On Live Studio -->
          <div class="panel">
            <div class="panel-title">
              <span>Dynamic Island & Always-On Live Studio</span>
              <span>Real-time BLE visual controls</span>
            </div>
            <label>Active Line Badge</label>
            <div id="linePills" class="line-pills"></div>

            <div class="form-grid" style="margin-bottom: 12px;">
              <div>
                <label>Headline / Next Stop</label>
                <input id="liveHeadline" type="text" value="Nuevos Ministerios" />
              </div>
              <div>
                <label>Dynamic Island Right Pill</label>
                <input id="liveCompactRight" type="text" value="4m · 42" />
              </div>
            </div>

            <div class="slider-row">
              <div class="slider-head"><span>Train Speed</span><span id="speedVal">42 km/h</span></div>
              <input id="speedSlider" type="range" min="0" max="300" step="2" value="42" oninput="onSliderInput()" onchange="pushLiveActivity()" />
            </div>
            <div class="slider-row">
              <div class="slider-head"><span>Next Stop ETA</span><span id="etaVal">4 min</span></div>
              <input id="etaSlider" type="range" min="1" max="60" step="1" value="4" oninput="onSliderInput()" onchange="pushLiveActivity()" />
            </div>
            <div class="slider-row">
              <div class="slider-head"><span>Journey Progress</span><span id="progVal">58%</span></div>
              <input id="progSlider" type="range" min="5" max="100" step="1" value="58" oninput="onSliderInput()" onchange="pushLiveActivity()" />
            </div>

            <div class="toggles">
              <button id="togTunnel" class="toggle-btn on" onclick="toggleField('inTunnel')">Tunnel BLE Mode</button>
              <button id="togTSR" class="toggle-btn on" onclick="toggleField('ltvActive')">Adif TSR Active</button>
              <button id="togDoors" class="toggle-btn" onclick="toggleDoors()">Doors: Right</button>
              <select id="liveModeSelect" style="width:auto;" onchange="pushLiveActivity()">
                <option value="onboard">Onboard Telemetry Layout</option>
                <option value="platform">Platform Hero Layout</option>
                <option value="pa">High-Contrast PA Layout</option>
              </select>
            </div>
            <div class="row-end">
              <button class="btn btn-primary" onclick="pushLiveActivity()">Apply Changes Over BLE</button>
            </div>
          </div>

          <!-- Multilingual PA Broadcaster -->
          <div class="panel">
            <div class="panel-title">
              <span>Live PA Caption Broadcaster (Whisper + Translator)</span>
              <span>Displays directly on Lock Screen & Floating Banner</span>
            </div>
            <div class="chips">
              <button class="chip" onclick="triggerScenario('pa_track_change')">PA: Track Change (Urgent)</button>
              <button class="chip" onclick="triggerScenario('pa_ltv')">PA: Tunnel TSR Slowdown</button>
              <button class="chip" onclick="triggerScenario('pa_next_stop')">PA: Next Stop Doors Right</button>
              <button class="chip" onclick="triggerScenario('pa_ave_cafe')">PA: AVE Café Open</button>
            </div>
            <div class="form-grid">
              <div style="grid-column: 1 / -1;">
                <label>Custom Live PA Subtitle</label>
                <input id="paText" type="text" value="Next stop: Chamartín. High-speed AVE & Cercanías connections available." />
              </div>
            </div>
            <div class="row-end">
              <select id="paUrgency" style="width:auto;">
                <option value="info">Notice</option>
                <option value="warning">Advisory</option>
                <option value="critical">Urgent</option>
              </select>
              <button class="btn btn-amber" onclick="sendCustomPA()">Broadcast Live PA</button>
            </div>
          </div>
        </section>

        <!-- Sticky Right Column: iPhone Mirror + Event Log -->
        <aside class="mirror-col">
          <div class="iphone-shell">
            <div class="di-wrapper">
              <div class="di-compact">
                <span id="diLineBadge" class="di-badge" style="background:#1E0C7D;color:#fff;">C-4a</span>
                <span id="diRightPill" class="di-right">4m · 42</span>
              </div>
            </div>

            <div class="status-time">
              <div class="date-str">Live Lock Screen Preview</div>
              <div class="clock" id="mirrorClock">13:30</div>
            </div>

            <div id="notifToast" class="notif-toast">
              <div class="notif-hdr"><span>TRENLINK · BLE</span><span>now</span></div>
              <div id="toastTitle" class="notif-title">Alert</div>
              <div id="toastBody" class="notif-body">Message</div>
            </div>

            <div id="laCard" class="la-card amber">
              <div class="la-top">
                <div style="display:flex;align-items:center;gap:8px;min-width:0;">
                  <span id="laBadge" class="di-badge" style="background:#1E0C7D;color:#fff;">C-4a</span>
                  <div style="min-width:0;">
                    <div id="laDest" class="la-dest">Alcobendas-S.S. Reyes</div>
                    <div id="laMeta" class="la-meta">Cercanías · 465 Civia · #27252</div>
                  </div>
                </div>
                <span id="laBleBadge" class="la-ble">BLE · TUNNEL</span>
              </div>
              <div class="la-mid">
                <div>
                  <div id="laKicker" class="la-kicker">NEXT STOP</div>
                  <div id="laHeadline" class="la-big">Nuevos Ministerios</div>
                </div>
                <div style="text-align:right;">
                  <span id="laSpeed" class="la-speed">42 km/h</span>
                  <div id="laSub" class="la-meta" style="margin-top:4px;">In 4 min · Doors Right</div>
                </div>
              </div>
              <div class="progress-track">
                <div id="laProgress" class="progress-fill" style="width:58%;"></div>
              </div>
              <div id="laStrip" class="la-strip amber">Adif TSR 45 km/h (+4 min) · Sol Tunnel</div>
            </div>

            <div class="di-expanded">
              <div class="di-exp-top">
                <span id="expLineBadge" class="di-badge" style="background:#1E0C7D;color:#fff;">C-4a</span>
                <span style="font-size:11px;color:#6ee7b7;font-weight:700;">Dynamic Island Expanded</span>
              </div>
              <div class="di-exp-center">
                <div id="expHeadline" class="di-exp-head">Nuevos Ministerios</div>
                <div id="expSub" class="di-exp-sub">In 4 min · Doors Right</div>
              </div>
            </div>
          </div>

          <div class="panel">
            <div class="panel-title">
              <span>Live BLE Broadcast Log</span>
              <span id="logCount">0 events</span>
            </div>
            <div id="logBox" class="log-box"></div>
          </div>
        </aside>
      </main>

      <script>
        const LINES = [
          { code: 'C-1', hex: '#2D98BB', dark: false },
          { code: 'C-2', hex: '#266923', dark: false },
          { code: 'C-3', hex: '#D3187D', dark: false },
          { code: 'C-4a', hex: '#1E0C7D', dark: false },
          { code: 'C-5', hex: '#FDD017', dark: true },
          { code: 'C-7', hex: '#FB0F0C', dark: false },
          { code: 'C-8', hex: '#808080', dark: false },
          { code: 'C-10', hex: '#BAC12D', dark: true },
          { code: 'AVE', hex: '#72096A', dark: false }
        ];

        let state = {
          lineCode: 'C-4a',
          inTunnel: true,
          ltvActive: true,
          doorsSide: 'Right',
          aodPreview: false
        };

        function updateClock() {
          const d = new Date();
          document.getElementById('mirrorClock').textContent =
            String(d.getHours()).padStart(2,'0') + ':' + String(d.getMinutes()).padStart(2,'0');
        }
        setInterval(updateClock, 1000);
        updateClock();

        function renderLinePills() {
          const wrap = document.getElementById('linePills');
          wrap.innerHTML = '';
          LINES.forEach(l => {
            const btn = document.createElement('button');
            btn.className = 'line-pill' + (state.lineCode === l.code ? ' selected' : '');
            btn.style.background = l.hex;
            btn.style.color = l.dark ? '#111' : '#fff';
            btn.textContent = l.code;
            btn.onclick = () => {
              state.lineCode = l.code;
              renderLinePills();
              pushLiveActivity();
            };
            wrap.appendChild(btn);
          });
        }
        renderLinePills();

        function toggleAODPreview() {
          state.aodPreview = !state.aodPreview;
          document.getElementById('aodPreviewBtn').classList.toggle('active', state.aodPreview);
          document.getElementById('laCard').classList.toggle('aod', state.aodPreview);
        }

        function onSliderInput() {
          document.getElementById('speedVal').textContent = document.getElementById('speedSlider').value + ' km/h';
          document.getElementById('etaVal').textContent = document.getElementById('etaSlider').value + ' min';
          document.getElementById('progVal').textContent = document.getElementById('progSlider').value + '%';
        }

        function toggleField(field) {
          state[field] = !state[field];
          document.getElementById('togTunnel').classList.toggle('on', state.inTunnel);
          document.getElementById('togTSR').classList.toggle('on', state.ltvActive);
          pushLiveActivity();
        }

        function toggleDoors() {
          state.doorsSide = state.doorsSide === 'Right' ? 'Left' : 'Right';
          document.getElementById('togDoors').textContent = 'Doors: ' + state.doorsSide;
          pushLiveActivity();
        }

        async function postJSON(url, payload) {
          const res = await fetch(url, {
            method: 'POST',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify(payload || {})
          });
          const data = await res.json();
          applyServerState(data);
        }

        async function triggerScenario(name) {
          await postJSON('/api/scenario', { scenario: name });
        }

        async function quickNotify(title, body, urgency, accentStyle, compactRightText) {
          document.getElementById('notifTitle').value = title;
          document.getElementById('notifBody').value = body;
          document.getElementById('notifUrgency').value = urgency;
          const forceNotification = document.getElementById('notifForceAOD').checked;
          showToast(title, body);
          await postJSON('/api/notify', {
            title, body, urgency, accentStyle, compactRightText,
            updateLiveActivity: true,
            forceNotification
          });
        }

        async function sendCustomNotification() {
          const title = document.getElementById('notifTitle').value;
          const body = document.getElementById('notifBody').value;
          const urgency = document.getElementById('notifUrgency').value;
          const updateLiveActivity = document.getElementById('notifUpdateLA').checked;
          const forceNotification = document.getElementById('notifForceAOD').checked;
          const styleMap = { critical: 'red', warning: 'amber', info: 'purple' };
          showToast(title, body);
          await postJSON('/api/notify', {
            title, body, urgency,
            accentStyle: styleMap[urgency] || 'purple',
            compactRightText: urgency === 'critical' ? 'ALERT!' : 'NOTICE',
            updateLiveActivity,
            forceNotification
          });
        }

        async function setPolicy(policy) {
          await postJSON('/api/policy', { policy });
        }

        async function pushLiveActivity() {
          const speedKmh = parseInt(document.getElementById('speedSlider').value, 10);
          const etaMinutes = parseInt(document.getElementById('etaSlider').value, 10);
          const progress = parseInt(document.getElementById('progSlider').value, 10) / 100.0;
          const headline = document.getElementById('liveHeadline').value;
          const compactRightText = document.getElementById('liveCompactRight').value || (etaMinutes + 'm · ' + speedKmh);
          const displayMode = document.getElementById('liveModeSelect').value;

          await postJSON('/api/live-activity', {
            lineCode: state.lineCode,
            headline,
            nextStopName: headline,
            etaMinutes,
            speedKmh,
            progress,
            inTunnel: state.inTunnel,
            ltvActive: state.ltvActive,
            doorsSide: state.doorsSide,
            displayMode,
            compactRightText,
            accentStyle: state.ltvActive ? 'amber' : 'purple'
          });
        }

        async function sendCustomPA() {
          const text = document.getElementById('paText').value;
          const urgency = document.getElementById('paUrgency').value;
          showToast('Live PA Caption', text);
          await postJSON('/api/pa', { text, urgency, sendNotification: true });
        }

        async function togglePulse() { await postJSON('/api/pulse', {}); }
        async function toggleStory() { await postJSON('/api/story', {}); }

        let toastTimer = null;
        function showToast(title, body) {
          const toast = document.getElementById('notifToast');
          document.getElementById('toastTitle').textContent = title;
          document.getElementById('toastBody').textContent = body;
          toast.classList.add('visible');
          if (toastTimer) clearTimeout(toastTimer);
          toastTimer = setTimeout(() => toast.classList.remove('visible'), 5000);
        }

        function applyServerState(data) {
          if (!data) return;
          const dot = document.getElementById('bleDot');
          const status = document.getElementById('bleStatusText');
          const clients = data.connectedClients || 0;
          dot.classList.toggle('connected', clients > 0);
          status.textContent = clients > 0
            ? (clients + ' iPhone connected (' + data.localName + ')')
            : ('Advertising ' + (data.localName || 'BLE') + ' · Waiting for iPhone');

          document.getElementById('pulseBtn').classList.toggle('active', !!data.speedPulseActive);
          document.getElementById('storyBtn').classList.toggle('active', !!data.autoStoryActive);
          if (data.notificationPolicy) {
            document.getElementById('policySelect').value = data.notificationPolicy;
          }

          const ev = data.currentEvent;
          if (ev) {
            const lineInfo = LINES.find(l => l.code.toLowerCase() === (ev.lineCode || '').toLowerCase()) || LINES[3];
            state.lineCode = lineInfo.code;
            state.inTunnel = !!ev.inTunnel;
            state.ltvActive = !!ev.ltvActive;
            state.doorsSide = ev.doorsSide || 'Right';

            ['diLineBadge', 'laBadge', 'expLineBadge'].forEach(id => {
              const el = document.getElementById(id);
              el.textContent = lineInfo.code;
              el.style.background = lineInfo.hex;
              el.style.color = lineInfo.dark ? '#111' : '#fff';
            });

            document.getElementById('diRightPill').textContent = ev.compactRightText || (ev.etaMinutes + 'm · ' + ev.speedKmh);
            document.getElementById('laDest').textContent = ev.destination;
            document.getElementById('laMeta').textContent = ev.serviceTitle + ' · #' + ev.trainNumber;
            document.getElementById('laBleBadge').textContent = ev.inTunnel ? 'BLE · TUNNEL' : 'BLE DIRECT';
            document.getElementById('laKicker').textContent = ev.displayMode === 'platform' ? 'PLATFORM VERIFICATION' : (ev.displayMode === 'pa' ? 'LIVE PA CAPTION' : 'NEXT STOP');
            document.getElementById('laHeadline').textContent = ev.headline;
            document.getElementById('expHeadline').textContent = ev.headline;
            document.getElementById('laSpeed').textContent = ev.speedKmh + ' km/h';
            document.getElementById('laSub').textContent = ev.subheadline;
            document.getElementById('expSub').textContent = ev.subheadline;
            document.getElementById('laProgress').style.width = Math.round((ev.progress || 0.5) * 100) + '%';

            const laCard = document.getElementById('laCard');
            laCard.className = 'la-card ' + (ev.accentStyle || 'purple') + (state.aodPreview ? ' aod' : '');

            const strip = document.getElementById('laStrip');
            if (ev.platformAlert) {
              strip.style.display = 'block';
              strip.className = 'la-strip red';
              strip.textContent = ev.platformAlert;
            } else if (ev.latestPASubtitle) {
              strip.style.display = 'block';
              strip.className = 'la-strip pa';
              strip.textContent = ev.latestPASubtitle;
            } else if (ev.ltvActive) {
              strip.style.display = 'block';
              strip.className = 'la-strip amber';
              strip.textContent = 'Adif TSR ' + ev.ltvLimitKmh + ' km/h (+' + ev.delayMinutes + ' min) · ' + ev.ltvReason;
            } else {
              strip.style.display = 'none';
            }

            if (ev.sendNotification && ev.notificationTitle && window.__lastNotifId !== ev.id) {
              window.__lastNotifId = ev.id;
              showToast(ev.notificationTitle, ev.notificationBody || ev.subheadline);
            }
          }

          if (Array.isArray(data.logs)) {
            document.getElementById('logCount').textContent = data.logs.length + ' events';
            const box = document.getElementById('logBox');
            box.innerHTML = data.logs.map(item =>
              '<div class="log-item"><span class="log-time">' + item.time + '</span><strong>[' + item.kind + ']</strong> ' + item.message + '</div>'
            ).join('');
          }
        }

        async function pollState() {
          try {
            const res = await fetch('/api/state');
            const data = await res.json();
            applyServerState(data);
          } catch (_) {}
        }
        setInterval(pollState, 1500);
        pollState();
      </script>
    </body>
    </html>
    """
}
#endif
