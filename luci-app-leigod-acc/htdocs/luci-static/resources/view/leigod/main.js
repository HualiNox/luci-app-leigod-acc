'use strict';
'require view';
'require dom';
'require poll';
'require uci';
'require ui';
'require rpc';
'require form';

var callStatus = rpc.declare({
	object: 'luci.leigod',
	method: 'status',
	expect: {}
});

var callMeta = rpc.declare({
	object: 'luci.leigod',
	method: 'meta',
	expect: {}
});

var callPause = rpc.declare({
	object: 'luci.leigod',
	method: 'pause',
	expect: {}
});

var callInitAction = rpc.declare({
	object: 'luci',
	method: 'setInitAction',
	params: [ 'name', 'action' ],
	expect: { result: false }
});

function ensureStylesheet() {
	var href = L.resource('leigod/leigod.css');
	if (!document.querySelector('link[data-leigod-css]')) {
		document.head.appendChild(E('link', {
			'rel': 'stylesheet',
			'href': href,
			'data-leigod-css': '1'
		}));
	}
}

function makeRow(label, content, isLast) {
	return E('div', { 'class': 'cbi-value' + (isLast ? ' cbi-value-last' : '') }, [
		E('label', { 'class': 'cbi-value-title' }, label),
		E('div', { 'class': 'cbi-value-field' }, content)
	]);
}

function makeCatChip(label, code) {
	if (code === '1') {
		return E('span', { 'class': 'ifacebadge' }, [
			E('span', { 'class': 'lg-dot ok' }),
			E('span', { 'class': 't-ok' }, label),
			' ',
			E('span', { 'class': 'lg-muted' }, _('Accelerating'))
		]);
	}
	if (code === '3') {
		return E('span', { 'class': 'ifacebadge' }, [
			E('span', { 'class': 'lg-dot warn' }),
			E('span', { 'class': 't-warn' }, label),
			' ',
			E('span', { 'class': 'lg-muted' }, _('Paused'))
		]);
	}
	if (code === '2') {
		return E('span', { 'class': 'ifacebadge' }, [
			E('span', { 'class': 'lg-dot' }),
			E('span', { 'class': 'lg-muted' }, label + ' ' + _('Stopped'))
		]);
	}
	return E('span', { 'class': 'ifacebadge' }, [
		E('span', { 'class': 'lg-dot' }),
		E('span', { 'class': 'lg-muted' }, label + ' ' + _('Idle'))
	]);
}

function makeCodeList(spaceSeparated) {
	var parts = (spaceSeparated || '').trim().split(/\s+/).filter(Boolean);
	return parts.map(function(item) {
		return E('span', { 'class': 'ifacebadge lg-mono' }, item);
	});
}

function formatCategoryLabel(cat) {
	switch (cat) {
		case 'Game':
		case 'Handheld': return _('Game Consoles');
		case 'PC':         return _('PC');
		case 'Phone':      return _('Phones');
		default:           return _('Other');
	}
}

function formatAreaLabel(area) {
	if (!area) return '';
	var map = {
		hk: _('Hong Kong'),
		jp: _('Japan'),
		tw: _('Taiwan'),
		kr: _('Korea'),
		us: _('United States'),
		eu: _('Europe'),
		sea: _('Southeast Asia'),
		asia: _('Asia'),
		au: _('Australia'),
		ru: _('Russia'),
		de: _('Germany'),
		global: _('Global'),
		download: _('Download')
	};
	var k = String(area).toLowerCase();
	if (map[k]) return map[k] + ' (' + area + ')';
	return String(area).toUpperCase();
}

function formatRateKb(kb) {
	if (kb == null || kb < 0) return null;
	if (kb === 0) return _('Unlimited');
	var mbps = Math.round((kb * 8) / 1024 * 10) / 10;
	if (kb >= 1024) {
		var mbs = (kb % 1024 === 0) ? String(kb / 1024) : (kb / 1024).toFixed(1);
		return mbs + ' MB/s (' + mbps + ' Mbps)';
	}
	return kb + ' KB/s (' + mbps + ' Mbps)';
}

function formatRateBps(bps) {
	if (bps == null || bps < 0) return null;
	if (bps === 0) return '0 B/s';
	var mbps = Math.round((bps * 8) / 1048576 * 10) / 10;
	if (bps >= 1048576) {
		var mbs = (bps / 1048576).toFixed(1).replace(/\.0$/, '');
		return mbs + ' MB/s (' + mbps + ' Mbps)';
	}
	if (bps >= 1024) {
		var kbs = (bps / 1024).toFixed(1).replace(/\.0$/, '');
		return kbs + ' KB/s' + (mbps > 0 ? ' (' + mbps + ' Mbps)' : '');
	}
	return bps + ' B/s';
}

function formatBytes(bytes) {
	if (bytes == null || bytes < 0) return '0 B';
	if (bytes >= 1073741824)
		return (bytes / 1073741824).toFixed(2).replace(/\.00$/, '') + ' GB';
	if (bytes >= 1048576)
		return (bytes / 1048576).toFixed(1).replace(/\.0$/, '') + ' MB';
	if (bytes >= 1024)
		return (bytes / 1024).toFixed(1).replace(/\.0$/, '') + ' KB';
	return bytes + ' B';
}

function makeLine(nodes) {
	return E('div', { 'class': 'lg-line' }, nodes);
}

function renderStatus(container, d) {
	if (!container || !d)
		return;

	var rows = [];
	var alerts = [];

	// Service phase
	var svcNodes;
	if (d.phase === 'ready') {
		svcNodes = makeLine([
			E('span', { 'class': 'lg-inline' }, [
				E('span', { 'class': 'lg-dot ok' }),
				E('span', { 'class': 't-ok' }, _('Ready'))
			])
		]);
	} else if (d.phase === 'starting') {
		svcNodes = makeLine([
			E('span', { 'class': 'lg-inline' }, [
				E('span', { 'class': 'lg-dot warn' }),
				E('span', { 'class': 't-warn' }, _('Starting') + '\u2026')
			]),
			E('span', { 'class': 'lg-muted' }, '\u2013 ' + _('waiting for control port 5588'))
		]);
	} else {
		svcNodes = makeLine([
			E('span', { 'class': 'lg-inline' }, [
				E('span', { 'class': 'lg-dot bad' }),
				E('span', { 'class': 't-bad' }, _('Not running'))
			])
		]);
	}
	rows.push([ _('Service'), svcNodes ]);

	// Running info (arch + mode + backend)
	var modeMap = {
		'tun': _('TUN mode'),
		'tproxy': _('TProxy mode')
	};
	var runParts = [ d.arch || '?' ];
	if (d.mode) runParts.push(modeMap[d.mode] || d.mode);
	if (d.backend) runParts.push(d.backend);
	rows.push([ _('Running'), makeLine([ E('span', {}, runParts.join(' \u00b7 ')) ]) ]);

	// Categories
	if (d.categories) {
		rows.push([ _('Categories'), makeLine([
			makeCatChip(_('Game Consoles'), d.categories.game),
			makeCatChip(_('PC'), d.categories.pc),
			makeCatChip(_('Phones'), d.categories.phone),
			makeCatChip(_('Other'), d.categories.unknown)
		]) ]);
	}

	// Tunnel interfaces (shown when TUN mode is active or tun_* exists)
	if (d.tun || d.mode === 'tun') {
		rows.push([ _('Tunnel'), makeLine(d.tun
			? makeCodeList(d.tun)
			: [ E('span', { 'class': 'lg-muted' }, _('none yet')) ]
		) ]);
	}

	// Boosted devices (+ fwmarks)
	if ((Array.isArray(d.boosted_devices) && d.boosted_devices.length) || d.boosted) {
		var boostNodes = [];
		if (Array.isArray(d.boosted_devices) && d.boosted_devices.length) {
			d.boosted_devices.forEach(function(bd) {
				boostNodes.push(E('span', { 'class': 'ifacebadge' }, [
					E('span', { 'class': 'lg-dot ok' }),
					bd.name ? (bd.name + ' (' + bd.ip + ')') : bd.ip
				]));
			});
		} else {
			(d.boosted || '').trim().split(/\s+/).filter(Boolean).forEach(function(ip) {
				boostNodes.push(E('span', { 'class': 'ifacebadge' }, [
					E('span', { 'class': 'lg-dot ok' }),
					ip
				]));
			});
		}
		if (d.marks) {
			boostNodes.push(E('span', { 'class': 'lg-muted' }, _('fwmark') + ': ' + d.marks));
		}
		rows.push([ _('Boosted devices'), makeLine(boostNodes) ]);
	} else {
		rows.push([ _('Boosted devices'), makeLine([
			E('span', { 'class': 'lg-muted' }, _('none - start acceleration in the Leigod app'))
		]) ]);
	}

	// Active nodes & rate limits
	if (Array.isArray(d.sessions) && d.sessions.length) {
		var nodeLines = [];
		var limitLines = [];
		var multi = d.sessions.length > 1;

		d.sessions.forEach(function(sess) {
			var catLabel = formatCategoryLabel(sess.category);
			var isPaused = (sess.state === '3');

			var badgeParts = [
				E('span', { 'class': 'lg-dot ' + (isPaused ? 'warn' : 'ok') }),
				E('span', { 'class': isPaused ? 't-warn' : 't-ok' }, catLabel)
			];
			if (sess.name)
				badgeParts.push(' \u00b7 ' + sess.name);
			if (sess.area)
				badgeParts.push(' \u00b7 ' + formatAreaLabel(sess.area));
			else if (!sess.name && sess.game_id)
				badgeParts.push(' \u00b7 ' + sess.game_id);

			var tipParts = [];
			if (sess.game_id) tipParts.push(_('Game ID') + ': ' + sess.game_id);
			if (sess.devices) tipParts.push(_('Devices') + ': ' + sess.devices);

			var lineNodes = [
				E('span', {
					'class': 'ifacebadge',
					'title': tipParts.length ? tipParts.join('\n') : null
				}, badgeParts)
			];
			if (sess.node)
				lineNodes.push(E('span', { 'class': 'lg-mono' }, sess.node));

			var metrics = [];
			if (sess.delay_ms != null && sess.delay_ms >= 0)
				metrics.push(sess.delay_ms + ' ms');
			if (sess.loss_pct != null && sess.loss_pct >= 0)
				metrics.push(sess.loss_pct + '% ' + _('loss'));
			if (metrics.length)
				lineNodes.push(E('span', { 'class': 'lg-muted' }, metrics.join(' \u00b7 ')));

			nodeLines.push(makeLine(lineNodes));

			var lim = sess.limit;
			if (lim) {
				var limItems = [];
				var addLim = function(lbl, val) {
					var txt = formatRateKb(val);
					if (!txt) return;
					if (limItems.length > 0)
						limItems.push(E('span', { 'class': 'lg-muted' }, '\u00b7'));
					limItems.push(E('span', {}, [
						E('span', { 'class': 'lg-muted' }, lbl + ' '),
						E('span', { 'class': 'lg-mono' }, txt)
					]));
				};
				if (lim.down_kb >= 0) addLim(_('Down'), lim.down_kb);
				if (lim.up_kb >= 0) addLim(_('Up'), lim.up_kb);
				if (lim.play_kb >= 0 && lim.play_kb !== lim.up_kb) addLim(_('Play'), lim.play_kb);
				if (lim.data_kb >= 0 && lim.data_kb !== lim.down_kb) addLim(_('Data'), lim.data_kb);
				if (lim.cdn_kb >= 0) addLim(_('CDN'), lim.cdn_kb);

				if (limItems.length) {
					if (multi)
						limItems.unshift(E('span', { 'class': 'ifacebadge' }, catLabel));
					limitLines.push(makeLine(limItems));
				}
			}
		});

		if (nodeLines.length)
			rows.push([ _('Active nodes'), nodeLines ]);
		if (limitLines.length)
			rows.push([ _('Rate limit'), limitLines ]);
	}

	// Proxy route speed
	if (d.route_traffic) {
		var rt = d.route_traffic;
		var tip = (rt.rx_bytes >= 0 && rt.tx_bytes >= 0)
			? _('Session traffic') + ': \u2193 ' + formatBytes(rt.rx_bytes) + ' / \u2191 ' + formatBytes(rt.tx_bytes)
			: null;
		if (rt.rx_bps >= 0 && rt.tx_bps >= 0) {
			rows.push([ _('Proxy speed'), makeLine([
				E('span', { 'title': tip }, [
					E('span', { 'class': 'lg-muted' }, _('Down') + ' '),
					E('span', { 'class': 'lg-mono' }, formatRateBps(rt.rx_bps))
				]),
				E('span', { 'class': 'lg-muted' }, '\u00b7'),
				E('span', { 'title': tip }, [
					E('span', { 'class': 'lg-muted' }, _('Up') + ' '),
					E('span', { 'class': 'lg-mono' }, formatRateBps(rt.tx_bps))
				])
			]) ]);
		} else {
			rows.push([ _('Proxy speed'), makeLine([
				E('span', { 'class': 'lg-muted', 'title': tip }, _('Measuring') + '\u2026')
			]) ]);
		}
	}

	// Proxy coexistence chips
	if (Array.isArray(d.sync) && d.sync.length) {
		var chips = [];
		d.sync.forEach(function(s) {
			if (s.mode === 'off') {
				chips.push(E('span', { 'class': 'ifacebadge' }, [
					E('span', { 'class': 'lg-dot' }),
					E('span', { 'class': 'lg-muted' }, s.label + ' ' + _('left alone'))
				]));
				return;
			}
			if (!s.running) {
				chips.push(E('span', { 'class': 'ifacebadge' }, [
					E('span', { 'class': 'lg-dot warn' }),
					E('span', { 'class': 't-warn' }, s.label),
					' ',
					E('span', { 'class': 'lg-muted' }, _('not running'))
				]));
				return;
			}
			var parts = [
				E('span', { 'class': 'lg-dot ok' }),
				E('span', { 'class': 't-ok' }, s.label)
			];
			if (s.exempted > 0) {
				parts.push(' ');
				parts.push(E('strong', {}, String(s.exempted)));
				parts.push(' ');
				parts.push(E('span', { 'class': 'lg-muted' },
					s.mode === 'bypass' ? _('devices excluded') : _('devices split')));
			} else {
				parts.push(' ');
				parts.push(E('span', { 'class': 'lg-muted' }, _('nothing to exempt')));
			}
			if (s.note === 'tun-only') {
				parts.push(' ');
				parts.push(E('span', {
					'class': 't-warn',
					'title': _('Only its TUN mode with auto-redirect is handled.')
				}, '!'));
			}
			chips.push(E('span', { 'class': 'ifacebadge' }, parts));
		});
		rows.push([ _('Coexistence'), makeLine(chips) ]);
	}

	// Last scheduled pause
	if (d.last_pause) {
		var pauseText = String(d.last_pause).replace(/\|/g, ' \u00b7 ');
		rows.push([ _('Last scheduled pause'), makeLine([ E('span', { 'class': 'lg-muted' }, pauseText) ]) ]);
	}

	// Alerts
	if (d.no_bootstart) {
		alerts.push(E('div', { 'class': 'alert-message error' }, [
			E('strong', {}, _('Will not start after a reboot')),
			E('br'),
			_('Boot start is off although the service is enabled. Save & Apply, or run'),
			' ',
			E('code', {}, '/etc/init.d/acc enable'),
			' ',
			_('to turn it back on.')
		]));
	}

	if (d.foreign) {
		alerts.push(E('div', { 'class': 'alert-message error' }, [
			E('strong', {}, _('Conflicting Leigod installation')),
			E('br'),
			E('code', {}, d.foreign),
			E('br'),
			_('Run'),
			' ',
			E('code', {}, '/etc/init.d/acc takeover'),
			' ',
			_('to hand over cleanly.')
		]));
	}

	if (d.running && !d.upnp) {
		alerts.push(E('div', { 'class': 'alert-message warning' }, [
			E('strong', {}, _('UPnP (miniupnpd) is not running')),
			E('br'),
			_('The Leigod mobile app relies on UPnP to discover this router on the LAN. Enable UPnP if the app cannot find your router.')
		]));
	}

	var out = rows.map(function(r, i) {
		return makeRow(r[0], r[1], i === rows.length - 1);
	}).concat(alerts);

	dom.content(container, out);
}

function buildCoexDescription() {
	return E('div', { 'class': 'lg-coex-desc' }, [
		E('p', {}, _(
			'Leigod and transparent proxies both intercept LAN traffic in netfilter. Without coexistence rules one silently overrides the other. This engine inserts temporary nftables return rules at the head of each proxy\'s chains only while a device is actively accelerated, and removes them automatically once acceleration stops.'
		)),
		E('ul', {}, [
			E('li', {}, [
				E('strong', {}, _('Split the traffic')),
				' \u2014 ',
				_('exempts packets marked by Leigod (tproxy_table / GAMEACC), routed into tun_*, or outside Leigod\'s direct_* bypass list. Non-game traffic stays on the proxy.')
			]),
			E('li', {}, [
				E('strong', {}, _('Take whole devices off the proxy')),
				' \u2014 ',
				_('the blunt fallback: a boosted device skips the proxy completely while accelerated, and returns to the proxy once stopped.')
			]),
			E('li', {}, [
				E('strong', {}, _('Leave it alone')),
				' \u2014 ',
				_('no rules are injected into this proxy.')
			])
		])
	]);
}

function buildHowtoContent() {
	return E('div', { 'class': 'lg-howto' }, [
		E('h4', {}, _('Quick start')),
		E('ol', {}, [
			E('li', {}, [
				_('Under General, tick Enable, keep TProxy mode (nftables native on OpenWrt 22.03+) selected, and click Save & Apply. On first start the router automatically downloads the official acc-gw.router bundle for your CPU architecture.')
			]),
			E('li', {}, [
				_('Wait for the Status panel above to show Ready. Make sure UPnP (miniupnpd) is enabled and your phone is on the same LAN (set any downstream wireless router to AP mode).')
			]),
			E('li', {}, [
				_('Install the Leigod mobile app, log in, scan or discover this router, and start accelerating a category (Console, PC, Phone or VR).')
			]),
			E('li', {}, [
				_('Check LAN Device Classification below if a device is listed under Unclassified, and disable Private / Random MAC address on devices you want to accelerate.')
			])
		]),
		E('div', { 'class': 'lg-qr' }, [
			E('div', { 'class': 'lg-qr-item' }, [
				E('img', { 'src': L.resource('leigod/leigodapp.png'), 'alt': 'Leigod App' }),
				E('div', {}, _('Download Leigod App'))
			]),
			E('div', { 'class': 'lg-qr-item' }, [
				E('img', { 'src': L.resource('leigod/leigodbind.png'), 'alt': 'Leigod Bind Guide' }),
				E('div', {}, _('Router Binding Guide'))
			])
		]),
		E('h4', {}, _('Notes for phones and proxy coexistence')),
		E('ul', {}, [
			E('li', {}, [
				E('strong', {}, 'OpenClash / Nikki'),
				': ',
				_('use redir-host DNS mode, or add game consoles to OpenClash\'s LAN bypass list when using fake-ip so Leigod sees real game server IP addresses.')
			]),
			E('li', {}, [
				E('strong', {}, _('Android / IPv6')),
				': ',
				_('Leigod accelerates IPv4 only. If mobile games bypass acceleration, disable IPv6 RA / DHCPv6 on the LAN interface and reconnect Wi-Fi.')
			]),
			E('li', {}, [
				E('strong', {}, _('iOS devices')),
				': ',
				_('forget and reconnect Wi-Fi once after enabling the plugin so Leigod can classify the device accurately.')
			]),
			E('li', {}, [
				E('strong', {}, _('Scheduled pause')),
				': ',
				_('Leigod bills by the minute and can be paused anytime. Configure daily auto-pause under the Scheduled pause tab.')
			]),
			E('li', {}, [
				E('strong', {}, _('Diagnostics')),
				': ',
				_('run over SSH to snapshot nftables tproxy_table, policy routes, ipsets and coexistence counters:'),
				' ',
				E('code', {}, '/usr/libexec/leigod/leigod-route-check')
			])
		])
	]);
}

return view.extend({
	load: function() {
		return Promise.all([
			L.resolveDefault(callStatus(), {}),
			L.resolveDefault(callMeta(), {}),
			uci.load('accelerator')
		]);
	},

	render: function(data) {
		ensureStylesheet();

		var statusData = data[0] || {};
		var meta = data[1] || {};
		var interfaces = Array.isArray(meta.interfaces) && meta.interfaces.length
			? meta.interfaces : [ 'br-lan' ];
		var backends = Array.isArray(meta.backends) ? meta.backends : [];
		var devices = Array.isArray(meta.devices) ? meta.devices : [];

		this._lastRunning = !!statusData.running;

		var statusBody = E('div', { 'id': 'lg-status' }, [
			E('em', {}, _('Collecting data...'))
		]);
		renderStatus(statusBody, statusData);

		var m, s, d, o;

		m = new form.Map(
			'accelerator',
			_('Leigod Game Accelerator'),
			_('Runs Leigod\'s official router accelerator (acc-gw) on OpenWrt with native nftables TProxy, multi-proxy coexistence and scheduled pause. See the How to use tab to bind your router.')
		);

		// -------------------------------------------------------------- Status
		s = m.section(form.GridSection, '_status');
		s.anonymous = true;
		s.parse = function() { return Promise.resolve(); };
		s.render = function() {
			return E('div', { 'class': 'cbi-section' }, [
				E('h3', {}, _('Status')),
				statusBody
			]);
		};

		// ------------------------------------------ Primary config (base)
		s = m.section(form.NamedSection, 'base', 'system');
		s.anonymous = true;
		s.addremove = false;

		s.tab('general', _('General'));
		s.tab('schedule', _('Scheduled pause'));
		if (backends.length > 0)
			s.tab('coexist', _('Coexistence'));
		s.tab('howto', _('How to use'));

		// ------------------------------------------------------------- general
		o = s.taboption('general', form.Flag, 'enabled', _('Enable'));
		o.default = '0';
		o.rmempty = false;

		o = s.taboption('general', form.ListValue, 'tun', _('Acceleration mode'),
			_('TProxy mode uses native nftables on OpenWrt 22.03+/25.12 with lower overhead and Linux 6.x reverse-path route protection. Switch to TUN mode only if your kernel lacks nft_tproxy / xt_TPROXY.'));
		o.value('0', _('TProxy mode (recommended, native nftables)'));
		o.value('1', _('TUN mode (tunnel fallback)'));
		o.default = '0';

		o = s.taboption('general', form.ListValue, 'backend', _('Firewall backend'),
			_('Automatic selects nftables when kmod-nft-tproxy is available, falling back to iptables on older releases.'));
		o.value('auto', _('Automatic (prefer nftables)'));
		o.value('nftables', _('nftables (fw4 native)'));
		o.value('iptables', _('iptables (legacy)'));
		o.default = 'auto';

		o = s.taboption('general', form.ListValue, 'neigh', _('Monitored LAN interface'),
			_('Interface scanned for LAN devices. Keep br-lan on a main router, or pick the active interface on a bypass / single-arm router.'));
		interfaces.forEach(function(ifc) {
			o.value(ifc, ifc);
		});
		o.default = 'br-lan';

		o = s.taboption('general', form.Flag, 'addfw',
			_('Open the firewall for Leigod tunnels'),
			_('Adds a firewall zone for Leigod\'s TUN interfaces (tun_+) and allows LAN forwarding into it. Required in TUN mode on OpenWrt 22.03 and newer.'));
		o.default = '1';
		o.depends('tun', '1');

		o = s.taboption('general', form.Flag, 'watchdog',
			_('Enable runtime watchdog'),
			_('Maintains RFC1918 throw routes in TProxy policy tables on Linux 6.x (preventing fib_validate_source packet drops) and auto-cleans stale ipset rules after TUN stop.'));
		o.default = '1';

		o = s.taboption('general', form.ListValue, 'coex_tabs', _('Proxies on the Coexistence tab'));
		o.value('auto', _('Only those installed on this router'));
		o.value('all', _('Every supported proxy'));
		o.default = 'auto';

		o = s.taboption('general', form.Flag, 'verify_hash',
			_('Verify bundle SHA256 on download'),
			_('Checks downloaded acc-bundle tarballs against custom sha256_<arch> digests in UCI when configured.'));
		o.default = '0';

		o = s.taboption('general', form.ListValue, 'arch_force', _('CPU architecture'),
			_('Only needed if automatic detection fails.'));
		o.value('', _('Detect automatically'));
		o.value('amd64', 'amd64 (x86_64)');
		o.value('arm64', 'arm64 (aarch64)');
		o.value('arm', 'arm (armv7/arm)');
		o.value('mipsel', 'mipsel (mips/mipsel)');
		o.default = '';
		o.rmempty = true;

		// ----------------------------------------------------- scheduled pause
		o = s.taboption('schedule', form.Flag, 'schedule_enabled', _('Enable scheduled pause'),
			_('Automatically pauses your Leigod account billing time every day at the selected hour via cron. Credentials are read from UCI at runtime and never exposed on the cron command line.'));
		o.default = '0';
		o.rmempty = false;

		o = s.taboption('schedule', form.ListValue, 'pause_time', _('Daily pause time'));
		for (var hr = 0; hr < 24; hr++) {
			var t = (hr < 10 ? '0' : '') + hr + ':00';
			o.value(t, t);
		}
		o.default = '01:00';
		o.depends('schedule_enabled', '1');

		o = s.taboption('schedule', form.Value, 'username', _('Phone number'),
			_('Leigod account phone number (mainland China +86).'));
		o.depends('schedule_enabled', '1');

		o = s.taboption('schedule', form.Value, 'password', _('Account password'));
		o.password = true;
		o.depends('schedule_enabled', '1');

		o = s.taboption('schedule', form.Button, '_pause_now', _('Pause billing now'),
			_('Test your saved credentials immediately by sending a pause request to Leigod.'));
		o.inputtitle = _('Pause now');
		o.inputstyle = 'apply';
		o.depends('schedule_enabled', '1');
		o.onclick = L.bind(function(ev) {
			var btn = ev.currentTarget;
			btn.disabled = true;
			btn.classList.add('spinning');
			return callPause().then(function(res) {
				btn.disabled = false;
				btn.classList.remove('spinning');
				var msg = (res && res.message) ? res.message : _('No response from leigod-pause.');
				ui.addNotification(null, E('p', {}, msg), (res && res.ok) ? 'info' : 'warning');
				return callStatus().then(function(st) {
					renderStatus(statusBody, st);
				});
			}).catch(function(err) {
				btn.disabled = false;
				btn.classList.remove('spinning');
				ui.addNotification(null, E('p', {}, String(err)), 'error');
			});
		}, this);

		// --------------------------------------------------------- coexistence
		if (backends.length > 0) {
			o = s.taboption('coexist', form.DummyValue, '_coexist_why', _('How coexistence works'));
			o.renderWidget = function() {
				return buildCoexDescription();
			};

			var NOTE = {
				openclash: _('Hooks openclash, openclash_mangle and openclash_dns_redirect inside inet fw4. Use Redir-Host mode (or exclude consoles from Fake-IP) so Leigod sees real game server IPs.'),
				nikki: _('Hooks dstnat and mangle_prerouting_lan inside inet nikki. Use redir-host DNS mode: fake-ip breaks game acceleration.'),
				homeproxy: _('Only sing-box TUN mode with auto-redirect (table inet sing-box) is handled. For fw4 redirect/TPROXY modes, exclude the device in HomeProxy Access Control.'),
				ssrplus: _('Hooks inet ss_spec and ip ss_spec_mangle with a renewing lease guard so SSR+ table snapshots cannot resurrect stale exemptions.'),
				ua3f: _('Hooks inet UA3F PREROUTING for TCP only, since UA3F does not touch UDP.')
			};

			var openclashBackend = null;
			var anyInstalled = false;

			backends.forEach(function(b) {
				if (b.installed) anyInstalled = true;
				if (b.id === 'openclash') openclashBackend = b;

				var opt = s.taboption('coexist', form.ListValue, b.id + '_mode', b.label, NOTE[b.id] || '');
				opt.value('cooperative', _('Split the traffic (recommended)'));
				if (b.id !== 'ua3f')
					opt.value('bypass', _('Take whole devices off the proxy'));
				opt.value('off', _('Leave it alone'));
				opt.default = 'cooperative';
				if (!b.installed)
					opt.depends('coex_tabs', 'all');
			});

			if (!anyInstalled) {
				o = s.taboption('coexist', form.DummyValue, '_no_proxies', _('Installed proxies'));
				o.depends('coex_tabs', 'auto');
				o.renderWidget = function() {
					return E('em', {}, _('No supported transparent proxies detected on this router.'));
				};
			}

			if (openclashBackend) {
				o = s.taboption('coexist', form.Flag, 'oc_manage_lan_ac',
					_('OpenClash: move boosted devices off its bypass list'),
					_('A device listed in OpenClash\'s lan_ac_black_ips skips the proxy entirely before split rules run. Turn this on to temporarily remove boosted devices from that list and restore them when stopped.'));
				o.default = '0';
				if (openclashBackend.installed) {
					o.depends('openclash_mode', 'cooperative');
				} else {
					o.depends({ 'openclash_mode': 'cooperative', 'coex_tabs': 'all' });
				}
			}

			o = s.taboption('coexist', form.Value, 'sync_interval', _('Re-check interval'),
				_('Seconds between polls of Leigod\'s active nftables sets, ipsets, fwmarks and tunnels.'));
			o.datatype = 'range(1,60)';
			o.default = '5';
		}

		// ---------------------------------------------------------- how to use
		o = s.taboption('howto', form.DummyValue, '_howto');
		o.renderWidget = function() {
			return buildHowtoContent();
		};

		// ------------------------------------------- LAN Device Classification
		d = m.section(form.NamedSection, 'device', 'hardware',
			_('LAN Device Classification'),
			_('Leigod accelerates devices by category (Console, PC, Phone, VR). Devices discovered on the monitored LAN interface appear below; set a device to None to exclude it from acceleration.'));
		d.anonymous = true;
		d.addremove = false;

		var catalogs = [
			[ 'game_catalog',    _('Game Consoles') ],
			[ 'pc_catalog',      _('PC / Handheld') ],
			[ 'phone_catalog',   _('Phones') ],
			[ 'vr_catalog',      _('VR Headsets') ],
			[ 'unknown_catalog', _('Unclassified') ],
			[ 'none_catalog',    _('Excluded (None)') ]
		];
		var catCounts = {};
		catalogs.forEach(function(c) {
			d.tab(c[0], c[1]);
			catCounts[c[0]] = 0;
		});

		devices.forEach(function(dev) {
			var raw = uci.get('accelerator', 'device', dev.key);
			var typ = parseInt(raw, 10);
			var catalog;
			if (typ === 0)
				catalog = 'none_catalog';
			else if (typ >= 1 && typ <= 3)
				catalog = 'game_catalog';
			else if (typ >= 4 && typ <= 6)
				catalog = 'pc_catalog';
			else if (typ >= 7 && typ <= 8)
				catalog = 'phone_catalog';
			else if (typ >= 20 && typ <= 22)
				catalog = 'vr_catalog';
			else
				catalog = 'unknown_catalog';

			catCounts[catalog]++;
			var devOpt = d.taboption(catalog, form.ListValue, dev.key, dev.label);
			devOpt.value('0', _('None (Do not accelerate)'));
			devOpt.value('1', 'Xbox');
			devOpt.value('2', 'Nintendo Switch');
			devOpt.value('3', 'PlayStation');
			devOpt.value('4', 'Steam Deck');
			devOpt.value('5', 'Windows');
			devOpt.value('6', 'MacBook');
			devOpt.value('7', 'Android');
			devOpt.value('8', 'iPhone');
			devOpt.value('20', 'Oculus / Meta Quest');
			devOpt.value('21', 'HTC Vive');
			devOpt.value('22', 'Pico');
			devOpt.value('9', _('Unknown'));
			devOpt.default = '9';
		});

		catalogs.forEach(function(c) {
			if (catCounts[c[0]] === 0) {
				var emptyOpt = d.taboption(c[0], form.DummyValue, '_empty_' + c[0]);
				emptyOpt.renderWidget = function() {
					return E('em', {}, _('No active devices in this category.'));
				};
			}
		});

		var self = this;

		// Keep boot-start symlink and service state in sync after Save & Apply
		var onApplied = function() {
			if (!statusBody.isConnected) {
				document.removeEventListener('uci-applied', onApplied);
				return;
			}
			uci.unload('accelerator');
			uci.load('accelerator').then(function() {
				var enabled = uci.get('accelerator', 'base', 'enabled');
				var bootAct = (enabled === '1') ? 'enable' : 'disable';
				return L.resolveDefault(callInitAction('acc', bootAct), null).then(function() {
					// If acc was stopped, procd had no active reload trigger registered,
					// so explicitly invoke reload to start or update cron.
					if (!self._lastRunning)
						return L.resolveDefault(callInitAction('acc', 'reload'), null);
					return null;
				});
			}).then(function() {
				window.setTimeout(function() {
					if (statusBody.isConnected) {
						L.resolveDefault(callStatus(), null).then(function(st) {
							if (st) {
								self._lastRunning = !!st.running;
								renderStatus(statusBody, st);
							}
						});
					}
				}, 800);
			});
		};
		document.addEventListener('uci-applied', onApplied);

		poll.add(function() {
			return L.resolveDefault(callStatus(), null).then(function(st) {
				if (st) {
					self._lastRunning = !!st.running;
					renderStatus(statusBody, st);
				}
			});
		}, 3);

		return m.render();
	}
});
