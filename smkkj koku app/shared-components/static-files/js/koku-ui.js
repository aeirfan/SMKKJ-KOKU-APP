(function ($) {
    "use strict";

    var THEME_KEY = "koku-theme-mode";
    var LANG_KEY = "koku-lang";
    var IC_REGEX = /^\d{6}-\d{2}-\d{4}$/;

    /* Store chart metadata for live Light/Dark re-theme without losing variant */
    var CHART_META = {};

    /* Exact semantic pill map for plain-text Bahasa Melayu IR cells */
    var PILL_MAP = {
        "Aktif": "koku-pill--success",
        "Hadir": "koku-pill--success",
        "Disahkan": "koku-pill--success",
        "Selesai": "koku-pill--success",
        "Tidak Dikunci": "koku-pill--success",
        "Ada": "koku-pill--success",

        "Bersebab": "koku-pill--warning",
        "Direkod": "koku-pill--warning",
        "Belum Dibayar": "koku-pill--warning",
        "Tamat": "koku-pill--warning",
        "Belum Dicipta": "koku-pill--warning",

        "Tidak Aktif": "koku-pill--danger",
        "Tidak Hadir": "koku-pill--danger",
        "Batal": "koku-pill--danger",
        "Dibatalkan": "koku-pill--danger",
        "Dikunci": "koku-pill--danger",
        "Tiada": "koku-pill--danger",

        "Badan Beruniform": "koku-pill--sky",
        "Kumpulan": "koku-pill--sky",
        "Kebangsaan": "koku-pill--sky",
        "Antarabangsa": "koku-pill--sky",

        "Sukan / Permainan": "koku-pill--teal",
        "Daerah": "koku-pill--teal",
        "Negeri": "koku-pill--teal",

        "Kelab / Persatuan": "koku-pill--lavender",
        "Individu": "koku-pill--lavender",
        "Sekolah": "koku-pill--lavender"
    };

    /* Sidebar section mapping keyed by canonical BM entry label */
    var SIDEBAR_SECTIONS = {
        "Papan Pemuka": { key: "main", bm: "UTAMA", en: "MAIN" },
        "Murid": { key: "dir", bm: "DIREKTORI", en: "DIRECTORY" },
        "Guru": { key: "dir", bm: "DIREKTORI", en: "DIRECTORY" },
        "Kumpulan Kokurikulum": { key: "dir", bm: "DIREKTORI", en: "DIRECTORY" },
        "Keahlian": { key: "dir", bm: "DIREKTORI", en: "DIRECTORY" },
        "Aktiviti": { key: "ops", bm: "OPERASI", en: "OPERATIONS" },
        "Kalendar & Jadual": { key: "ops", bm: "OPERASI", en: "OPERATIONS" },
        "Rekod Kehadiran": { key: "ops", bm: "OPERASI", en: "OPERATIONS" },
        "Pencapaian": { key: "ops", bm: "OPERASI", en: "OPERATIONS" },
        "Bayaran": { key: "fin", bm: "KEWANGAN & LAPORAN", en: "FINANCE & REPORTS" },
        "Pusat Laporan": { key: "fin", bm: "KEWANGAN & LAPORAN", en: "FINANCE & REPORTS" },
        "Pentadbiran": { key: "sys", bm: "SISTEM", en: "SYSTEM" }
    };

    /* Lossless BM -> EN dictionary (original BM stays default and canonical) */
    var BM_TO_EN = {
        /* Navigation & Chrome */
        "Papan Pemuka": "Dashboard",
        "Murid": "Students",
        "Guru": "Teachers",
        "Kumpulan Kokurikulum": "Co-Curricular Groups",
        "Keahlian": "Memberships",
        "Aktiviti": "Activities",
        "Kalendar & Jadual": "Calendar & Schedule",
        "Kalendar dan Jadual": "Calendar and Schedule",
        "Rekod Kehadiran": "Attendance",
        "Pencapaian": "Achievements",
        "Bayaran": "Payments",
        "Pusat Laporan": "Reports Hub",
        "Pentadbiran": "Administration",
        "Panduan": "Guide",
        "Panduan Pengguna": "User Guide",
        "Bantuan": "Help",
        "Bantuan Halaman": "Page Help",
        "Carian": "Search",
        "Carian Global": "Global Search",
        "Pratonton Peranan": "Role Preview",
        "Profil Saya": "My Profile",
        "Log Keluar": "Sign Out",
        "Log Masuk": "Sign In",
        "Sistem Pengurusan Kokurikulum — SMK Kampung Jawa": "Co-Curricular Management System — SMK Kampung Jawa",

        /* Page & Region Titles */
        "Senarai Murid": "Student List",
        "Profil Murid": "Student Profile",
        "Sejarah Murid": "Student History",
        "Pilih Murid": "Select Student",
        "Profil Ringkas Murid": "Student Summary",
        "Senarai Guru": "Teacher List",
        "Profil Guru": "Teacher Profile",
        "Butiran Kumpulan": "Group Details",
        "Keahlian Murid": "Student Memberships",
        "Rekod Keahlian": "Membership Record",
        "Senarai Aktiviti": "Activity List",
        "Butiran Aktiviti": "Activity Details",
        "Kalendar Aktiviti": "Activity Calendar",
        "Senarai Jadual Aktiviti": "Activity Schedule List",
        "Rekod Jadual": "Schedule Record",
        "Senarai Pencapaian": "Achievement List",
        "Rekod Pencapaian": "Achievement Record",
        "Rekod Bayaran": "Payment Records",
        "Butiran Bayaran": "Payment Details",
        "Laporan Kehadiran": "Attendance Report",
        "Laporan Keahlian": "Membership Report",
        "Laporan Keahlian Murid": "Student Membership Report",
        "Laporan Aktiviti": "Activity Report",
        "Laporan Pencapaian": "Achievement Report",
        "Laporan Bayaran": "Payment Report",
        "Akaun Pengguna": "User Accounts",
        "Akaun Pengguna dan Peranan": "User Accounts and Roles",
        "Butiran Pengguna dan Peranan": "User and Role Details",
        "Aktiviti Pengguna": "User Activity",
        "Keselamatan Halaman": "Page Security",
        "Ringkasan Kokurikulum": "Co-Curricular Summary",
        "Tindakan Saya — Kehadiran Belum Lengkap": "My Actions — Incomplete Attendance",
        "Keahlian Aktif Mengikut Kategori": "Active Memberships by Category",
        "Pecahan Status Kehadiran": "Attendance Status Breakdown",
        "Ahli Aktif Mengikut Kumpulan": "Active Members by Group",
        "Aktiviti Akan Datang": "Upcoming Activities",
        "Carian Merentas Modul SMKKJ KOKU": "Search Across SMKKJ KOKU Modules",
        "Hasil Carian": "Search Results",
        "Panduan Peranan dan Peraturan Utama SMKKJ KOKU": "User Roles and Core Rules Guide",
        "Panduan Halaman Semasa": "Current Page Guide",

        /* KPI Metric Titles */
        "MURID AKTIF": "ACTIVE STUDENTS",
        "Murid Aktif": "Active Students",
        "KUMPULAN AKTIF": "ACTIVE GROUPS",
        "Kumpulan Aktif": "Active Groups",
        "AKTIVITI AKAN DATANG": "UPCOMING ACTIVITIES",
        "HADIR BULAN INI": "PRESENT THIS MONTH",
        "Hadir Bulan Ini": "Present This Month",

        /* Table Headers & Form Labels */
        "Bil.": "No.",
        "BIL.": "NO.",
        "No. Kad Pengenalan": "IC Number",
        "NO. KAD PENGENALAN": "IC NUMBER",
        "Nama Penuh": "Full Name",
        "NAMA PENUH": "FULL NAME",
        "Nama Penuh Murid": "Student Full Name",
        "Nama Guru": "Teacher Name",
        "NAMA GURU": "TEACHER NAME",
        "Kelas": "Class",
        "KELAS": "CLASS",
        "Status": "Status",
        "STATUS": "STATUS",
        "Status Rekod": "Record Status",
        "Status Kehadiran": "Attendance Status",
        "Status / Tahap": "Status / Level",
        "STATUS / TAHAP": "STATUS / LEVEL",
        "Tarikh Dicipta": "Created Date",
        "TARIKH DICIPTA": "CREATED DATE",
        "Dikemas Kini": "Updated",
        "DIKEMAS KINI": "UPDATED",
        "Tindakan": "Action",
        "TINDAKAN": "ACTION",
        "Kategori": "Category",
        "KATEGORI": "CATEGORY",
        "Tajuk / Nama": "Title / Name",
        "TAJUK / NAMA": "TITLE / NAME",
        "Maklumat Tambahan": "Additional Info",
        "MAKLUMAT TAMBAHAN": "ADDITIONAL INFO",
        "Perincian": "Details",
        "PERINCIAN": "DETAILS",
        "Kumpulan": "Group",
        "KUMPULAN": "GROUP",
        "Mula": "Start",
        "MULA": "START",
        "Tamat": "End",
        "TAMAT": "END",
        "Lokasi": "Location",
        "LOKASI": "LOCATION",
        "Guru Penasihat": "Advisor Teacher",
        "GURU PENASIHAT": "ADVISOR TEACHER",
        "Nama Pengguna": "Username",
        "Kata Laluan": "Password",
        "Ingat nama pengguna": "Remember username",
        "Nama Pengguna APEX": "APEX Username",
        "NAMA PENGGUNA APEX": "APEX USERNAME",
        "Bil. Kumpulan Aktif": "Active Groups",
        "BIL. KUMPULAN AKTIF": "ACTIVE GROUPS",
        "Kata Kunci Carian": "Search Keyword",
        "Skop Carian": "Search Scope",
        "Semua Modul": "All Modules",
        "Catatan": "Remarks",
        "Jenis": "Type",
        "JENIS": "TYPE",
        "Direkod Oleh": "Recorded By",
        "DIREKOD OLEH": "RECORDED BY",
        "Kod": "Code",
        "KOD": "CODE",
        "Peranan": "Roles",
        "Tarikh": "Date",
        "TARIKH": "DATE",
        "Jumlah (RM)": "Amount (RM)",
        "JUMLAH (RM)": "AMOUNT (RM)",
        "Tahap": "Level",
        "TAHAP": "LEVEL",

        /* Buttons */
        "Daftar Murid": "Register Student",
        "Daftar Guru": "Register Teacher",
        "Daftar Kumpulan": "Add Group",
        "Tambah Keahlian": "Add Membership",
        "Tambah Aktiviti": "Add Activity",
        "Tambah Jadual": "Add Schedule",
        "Tambah Pencapaian": "Add Achievement",
        "Tambah Bayaran": "Add Payment",
        "Tambah Pengguna": "Add User",
        "Simpan Perubahan": "Save Changes",
        "Simpan Kehadiran": "Save Attendance",
        "Tandakan Semua Hadir": "Mark All Present",
        "Daftar": "Register",
        "Padam": "Delete",
        "Batal": "Cancel",
        "Tutup": "Close",
        "Cari": "Search",
        "Papar Sejarah": "View History",
        "Tukar / Kembali ke Pentadbir": "Switch / Return to Admin",

        /* Pill Badges */
        "Aktif": "Active",
        "Tidak Aktif": "Inactive",
        "Hadir": "Present",
        "Tidak Hadir": "Absent",
        "Bersebab": "Excused",
        "Disahkan": "Verified",
        "Direkod": "Recorded",
        "Belum Dibayar": "Unpaid",
        "Selesai": "Completed",
        "Dibatalkan": "Cancelled",
        "Dikunci": "Locked",
        "Tidak Dikunci": "Unlocked",
        "Belum Dicipta": "Not Created",
        "Ada": "Yes",
        "Tiada": "None",
        "Badan Beruniform": "Uniformed Unit",
        "Sukan / Permainan": "Sports / Games",
        "Kelab / Persatuan": "Club / Society",
        "Kebangsaan": "National",
        "Antarabangsa": "International",
        "Daerah": "District",
        "Negeri": "State",
        "Sekolah": "School",
        "Individu": "Individual",

        /* Empty States & Placeholders */
        "Cari murid, kumpulan, aktiviti, pencapaian...": "Search students, groups, activities, achievements...",
        "Taip kata kunci (cth. nama murid, kumpulan, aktiviti, atau pencapaian) untuk memulakan carian.": "Type a keyword (e.g. student name, group, activity, or achievement) to start searching.",
        "Semua jadual bagi kumpulan anda telah lengkap direkod kehadiran.": "All schedules for your groups have complete attendance records.",
        "- Pilih Murid -": "- Select Student -"
    };

    var BM_TO_EN_EXACT_COUNT_RE = /^(\d+)\s+ahli aktif belum direkod kehadiran\.$/;

    /* 1. Restore theme immediately (syncing iframe with top window if inside modal) */
    function readInitialTheme() {
        try {
            if (window.top && window.top !== window && window.top.document &&
                window.top.document.documentElement.classList.contains("koku-dark")) {
                return "dark";
            }
        } catch (e) {
            /* ignore cross-origin */
        }
        try {
            return window.localStorage.getItem(THEME_KEY) === "dark" ? "dark" : "light";
        } catch (e) {
            return "light";
        }
    }

    if (readInitialTheme() === "dark") {
        document.documentElement.classList.add("koku-dark");
    }

    function isDarkMode() {
        return document.documentElement.classList.contains("koku-dark");
    }

    function getLang() {
        try {
            if (window.top && window.top !== window && window.top.localStorage) {
                var topLang = window.top.localStorage.getItem(LANG_KEY);
                if (topLang === "en" || topLang === "bm") {
                    return topLang;
                }
            }
        } catch (e) {
            /* ignore */
        }
        try {
            return window.localStorage.getItem(LANG_KEY) === "en" ? "en" : "bm";
        } catch (e) {
            return "bm";
        }
    }

    function translateText(bmText, lang, isPill) {
        if (!bmText || lang !== "en") {
            return bmText;
        }
        var trimmed = bmText.trim();
        if (isPill && trimmed === "Tamat") {
            return bmText.replace(trimmed, "Ended");
        }
        if (BM_TO_EN[trimmed]) {
            return bmText.replace(trimmed, BM_TO_EN[trimmed]);
        }
        var m = BM_TO_EN_EXACT_COUNT_RE.exec(trimmed);
        if (m) {
            return m[1] + " active members missing attendance.";
        }
        return bmText;
    }

    /* 2. Oracle JET Chart Theme Helper (SPDK SMKKJ Palette — Live Slice & Label Colors) */
    function getChartColors(variant, dark) {
        var statusPalette = dark
            ? ["#6f9cc4", "#c9a37b", "#c97b7b"]
            : ["#355c82", "#739dc4", "#c97171"];
        var multiPalette = dark
            ? ["#7ba6cc", "#5fb3ad", "#9b8fd4", "#c9a37b", "#79b39f", "#c97b7b"]
            : ["#355c82", "#2b7a78", "#5b5ea6", "#b0652d", "#2e7d5b", "#c97171"];
        return {
            textPrimary: dark ? "#dce5ef" : "#1f2d3d",
            textSecondary: dark ? "#9eb2c7" : "#4e637a",
            gridColor: dark ? "rgba(128,170,211,0.22)" : "rgba(71,94,119,0.14)",
            palette: variant === "status" ? statusPalette : multiPalette,
            barColor: dark ? "#6f9cc4" : "#355c82"
        };
    }

    function getStatusColor(name, dark) {
        var n = String(name || "").toLowerCase();
        if (n.indexOf("tidak hadir") !== -1 || n.indexOf("absent") !== -1) {
            return dark ? "#c97b7b" : "#c97171";
        }
        if (n.indexOf("bersebab") !== -1 || n.indexOf("excused") !== -1) {
            return dark ? "#c9a37b" : "#739dc4";
        }
        if (n.indexOf("hadir") !== -1 || n.indexOf("present") !== -1) {
            return dark ? "#6f9cc4" : "#355c82";
        }
        return null;
    }

    function applyChartThemeOptions(options, variant) {
        var dark = isDarkMode();
        var theme = getChartColors(variant, dark);

        options.styleDefaults = $.extend(true, {}, options.styleDefaults, {
            colors: theme.palette,
            dataLabelStyle: {
                fontFamily: "Plus Jakarta Sans, sans-serif",
                fontSize: "12px",
                fontWeight: "600",
                color: theme.textPrimary
            }
        });

        options.legend = $.extend(true, {}, options.legend, {
            textStyle: {
                fontFamily: "Plus Jakarta Sans, sans-serif",
                fontSize: "12px",
                color: theme.textSecondary
            }
        });

        if (variant === "pie" || variant === "status") {
            options.styleDefaults.sliceLabelPosition = "outsideSlice";
            options.styleDefaults.maxInnerRadius = 0;
        } else {
            options.xAxis = $.extend(true, {}, options.xAxis, {
                tickLabel: {
                    style: {
                        fontFamily: "Plus Jakarta Sans, sans-serif",
                        fontSize: "11.5px",
                        color: theme.textSecondary
                    }
                },
                axisLine: { lineColor: theme.gridColor }
            });
            options.yAxis = $.extend(true, {}, options.yAxis, {
                tickLabel: {
                    style: {
                        fontFamily: "JetBrains Mono, monospace",
                        fontSize: "11.5px",
                        color: theme.textSecondary
                    }
                },
                majorTick: { lineColor: theme.gridColor }
            });
        }
        return options;
    }

    window.kokuInitChart = function (options, variant) {
        var chartType = variant || "bar";
        if (options && options.id) {
            CHART_META[options.id] = chartType;
        }
        applyChartThemeOptions(options, chartType);

        options.dataFilter = function (data) {
            var dark = isDarkMode();
            var theme = getChartColors(chartType, dark);
            var labelStyle = {
                fontFamily: "Plus Jakarta Sans, sans-serif",
                fontSize: "12px",
                fontWeight: "600",
                color: theme.textPrimary
            };

            if (data && Array.isArray(data.series)) {
                var singleSeriesMultiItem = (data.series.length === 1 &&
                    data.series[0].items && data.series[0].items.length > 1);

                data.series.forEach(function (s, idx) {
                    var sliceName = s.name || "";
                    var seriesColor = chartType === "status"
                        ? (getStatusColor(sliceName, dark) || theme.palette[idx % theme.palette.length])
                        : (chartType === "bar" ? theme.barColor : theme.palette[idx % theme.palette.length]);

                    /* Always override stale cached color so Dark/Light toggle recolors cleanly */
                    s.color = seriesColor;
                    s.labelStyle = labelStyle;

                    if (Array.isArray(s.items)) {
                        s.items.forEach(function (it, i) {
                            var itemColor;
                            if (chartType === "pie" || chartType === "status") {
                                if (singleSeriesMultiItem) {
                                    var itemName = (it && (it.name || it.label || "")) || "";
                                    itemColor = chartType === "status"
                                        ? (getStatusColor(itemName, dark) || theme.palette[i % theme.palette.length])
                                        : theme.palette[i % theme.palette.length];
                                } else {
                                    /* APEX Pie charts put each slice in its own 1-item series[idx]! */
                                    itemColor = seriesColor;
                                }
                            } else {
                                itemColor = theme.barColor;
                            }
                            it.color = itemColor;
                            it.labelStyle = labelStyle;
                        });
                    }
                });
            }
            return data;
        };

        return options;
    };

    function refreshCharts() {
        $(".koku-chart-region").each(function () {
            var $region = $(this);
            var regionId = $region.attr("id");
            var $jet = $region.find("[id$='_jet']");
            var variant = "bar";
            if ($jet.length) {
                var jetId = $jet.attr("id");
                variant = CHART_META[jetId] || "bar";
                if (variant === "bar") {
                    try {
                        var t = $jet.ojChart("option", "type");
                        if (t === "pie" || t === "donut") {
                            variant = (regionId && regionId.indexOf("status") !== -1) ? "status" : "pie";
                        }
                    } catch (e) {
                        /* ignore */
                    }
                }
                try {
                    if (typeof $jet.ojChart === "function") {
                        var opts = applyChartThemeOptions({}, variant);
                        $jet.ojChart("option", {
                            styleDefaults: opts.styleDefaults,
                            legend: opts.legend,
                            xAxis: opts.xAxis,
                            yAxis: opts.yAxis
                        });
                    }
                } catch (e) {
                    /* ignore charts not initialized */
                }
            }
            if (regionId && window.apex && apex.region && apex.region(regionId)) {
                try {
                    apex.region(regionId).refresh();
                } catch (e) {
                    /* ignore */
                }
            }
        });
    }

    /* 3. Safe DOM-only Pill Badges & Tabular-Nums in Interactive Reports */
    function decorateIrContainer($container) {
        $container.find("table.a-IRR-table tbody tr:not(.a-IRR-aggRow) td").each(function () {
            var td = this;
            if (td.classList.contains("koku-bil-col")) {
                return;
            }
            if (td.querySelector("a, button, input, select, span.koku-pill")) {
                return;
            }
            var text = (td.textContent || "").trim();
            if (!text) {
                return;
            }

            if (IC_REGEX.test(text) || td.classList.contains("u-tR")) {
                td.classList.add("koku-mono");
                return;
            }

            var pillClass = PILL_MAP[text];
            if (pillClass) {
                var span = document.createElement("span");
                span.className = "koku-pill " + pillClass;
                span.dataset.kokuBm = text;
                span.textContent = text;
                td.textContent = "";
                td.appendChild(span);
            }
        });
    }

    function decorateAllIrs(context) {
        var $ctx = context ? $(context) : $(document);
        var $irs = $ctx.find(".a-IRR");
        if ($irs.length) {
            $irs.each(function () {
                decorateIrContainer($(this));
            });
        } else {
            var $closest = $ctx.closest(".a-IRR");
            if ($closest.length) {
                decorateIrContainer($closest);
            }
        }
    }

    /* 4. Sidebar Section Headers (Zero Extra DOM <li> Nodes) */
    function mountSidebarSections(lang) {
        var $items = $("#t_TreeNav .a-TreeView-node--topLevel");
        if (!$items.length) {
            return;
        }
        var hasBayaran = false;
        $items.each(function () {
            var $lbl = $(this).find("> .a-TreeView-content .a-TreeView-label");
            var bm = $lbl.attr("data-koku-bm") || ($lbl.text() || "").trim();
            if (bm === "Bayaran") {
                hasBayaran = true;
            }
        });

        var seen = {};
        $items.each(function () {
            var li = this;
            li.removeAttribute("data-koku-section");
            var $lbl = $(li).find("> .a-TreeView-content .a-TreeView-label");
            var bm = $lbl.attr("data-koku-bm") || ($lbl.text() || "").trim();
            if (!$lbl.attr("data-koku-bm") && bm) {
                $lbl.attr("data-koku-bm", bm);
            }
            var sec = SIDEBAR_SECTIONS[bm];
            if (sec && !seen[sec.key]) {
                seen[sec.key] = true;
                var label;
                if (sec.key === "fin" && !hasBayaran) {
                    label = lang === "en" ? "REPORTS" : "LAPORAN";
                } else {
                    label = lang === "en" ? sec.en : sec.bm;
                }
                li.setAttribute("data-koku-section", label);
            }
        });
    }

    /* 5. Lossless BM | EN Translation Engine */
    function translateElement(el, lang) {
        if (!el || el.nodeType !== 1) {
            return;
        }
        /* Only translate leaf elements without child elements (or elements already tracked) */
        if (el.children.length > 0 && !el.dataset.kokuBm) {
            return;
        }
        var original = el.dataset.kokuBm;
        if (!original) {
            var current = (el.textContent || "").trim();
            if (!current) {
                return;
            }
            if (BM_TO_EN[current] || BM_TO_EN_EXACT_COUNT_RE.test(current)) {
                original = el.textContent;
                el.dataset.kokuBm = original;
            } else {
                return;
            }
        }
        el.textContent = translateText(original, lang, el.classList.contains("koku-pill"));
    }

    function translateAttr(el, attr, lang) {
        if (!el) {
            return;
        }
        var key = "kokuBm" + attr.charAt(0).toUpperCase() + attr.slice(1);
        var original = el.dataset[key];
        if (!original) {
            var current = (el.getAttribute(attr) || "").trim();
            if (!current || !BM_TO_EN[current]) {
                return;
            }
            original = current;
            el.dataset[key] = original;
        }
        el.setAttribute(attr, translateText(original, lang));
    }

    function applyLanguage(lang) {
        var active = lang === "en" ? "en" : "bm";
        document.documentElement.setAttribute("data-koku-lang", active);

        /* Update segmented pill buttons */
        $(".koku-lang-btn").each(function () {
            var isAct = this.getAttribute("data-lang") === active;
            this.classList.toggle("is-active", isAct);
            this.setAttribute("aria-pressed", isAct ? "true" : "false");
        });

        /* Translate UI selectors safely (textContent only) */
        var selectors = [
            ".t-TreeNav .a-TreeView-label",
            ".t-NavigationBar-item .t-Button-label",
            ".a-Menu-label",
            ".t-BreadcrumbRegion-titleText",
            ".t-Breadcrumb-label",
            ".t-Region-title",
            ".t-HeroRegion-title",
            ".koku-hero-sub",
            ".koku-login-sub",
            ".t-Login-title",
            ".a-CardView-title",
            ".a-CardView-mainContent",
            ".a-CardView-buttonLabel",
            ".t-Card-title",
            "table.a-IRR-table th.a-IRR-header > a",
            "table.a-IRR-table th.a-IRR-header > .a-IRR-headerLabel",
            ".a-IRR-noDataMsg",
            ".koku-pill",
            ".t-Button-label",
            ".t-Form-label",
            ".ui-dialog-title",
            "select option"
        ].join(", ");

        $(selectors).each(function () {
            translateElement(this, active);
        });

        /* Translate placeholders on inputs */
        $("input[placeholder], textarea[placeholder]").each(function () {
            translateAttr(this, "placeholder", active);
        });

        /* Update Theme toggle tooltip */
        $(".koku-theme-toggle").each(function () {
            updateToggleIcon(this, active);
        });

        /* Update sidebar section labels */
        mountSidebarSections(active);
    }

    /* 6. Header Controls: BM | EN Segmented Toggle + Light/Dark Toggle + Search Shortcut Hint */
    function updateToggleIcon(btn, lang) {
        var dark = isDarkMode();
        var activeLang = lang || getLang();
        btn.textContent = "";
        var icon = document.createElement("span");
        icon.className = dark ? "fa fa-sun-o" : "fa fa-moon-o";
        icon.setAttribute("aria-hidden", "true");
        btn.appendChild(icon);
        var title = dark
            ? (activeLang === "en" ? "Switch to Light Mode" : "Tukar ke Mod Cerah")
            : (activeLang === "en" ? "Switch to Dark Mode" : "Tukar ke Mod Gelap");
        btn.setAttribute("title", title);
        btn.setAttribute("aria-label", title);
    }

    function mountHeaderControls() {
        var $navBar = $(".t-NavigationBar").first();
        if (!$navBar.length) {
            return;
        }

        /* Add subtle Ctrl+K hint badge inside right-aligned Search trigger pill */
        var $searchBtn = $navBar.find(".koku-nav-search").first();
        if ($searchBtn.length && !$searchBtn.find(".koku-kbd").length) {
            var kbd = document.createElement("kbd");
            kbd.className = "koku-kbd";
            kbd.textContent = "Ctrl K";
            $searchBtn.append(kbd);
        }

        var $anchor = $searchBtn.length
            ? $searchBtn.closest(".t-NavigationBar-item")
            : $navBar.find(".has-username").closest(".t-NavigationBar-item");

        /* Mount BM | EN segmented toggle */
        if (!$navBar.find(".koku-lang-toggle").length) {
            var liLang = document.createElement("li");
            liLang.className = "t-NavigationBar-item";

            var group = document.createElement("div");
            group.className = "koku-lang-toggle";
            group.setAttribute("role", "group");
            group.setAttribute("aria-label", "Tukar Bahasa");

            ["bm", "en"].forEach(function (code) {
                var b = document.createElement("button");
                b.type = "button";
                b.className = "koku-lang-btn";
                b.setAttribute("data-lang", code);
                b.textContent = code.toUpperCase();
                b.addEventListener("click", function () {
                    try {
                        window.localStorage.setItem(LANG_KEY, code);
                    } catch (e) {
                        /* ignore */
                    }
                    applyLanguage(code);
                });
                group.appendChild(b);
            });

            liLang.appendChild(group);
            if ($anchor.length) {
                $anchor.before(liLang);
            } else {
                $navBar.append(liLang);
            }
        }

        /* Mount Light/Dark Mode toggle */
        if (!$navBar.find(".koku-theme-toggle").length) {
            var liTheme = document.createElement("li");
            liTheme.className = "t-NavigationBar-item";
            var btn = document.createElement("button");
            btn.type = "button";
            btn.className = "koku-theme-toggle";
            updateToggleIcon(btn);

            btn.addEventListener("click", function () {
                var nowDark = document.documentElement.classList.toggle("koku-dark");
                try {
                    window.localStorage.setItem(THEME_KEY, nowDark ? "dark" : "light");
                } catch (e) {
                    /* ignore */
                }
                updateToggleIcon(btn);
                refreshCharts();
            });

            liTheme.appendChild(btn);
            if ($anchor.length) {
                $anchor.before(liTheme);
            } else {
                $navBar.append(liTheme);
            }
        }
    }

    /* 7. Polish Login Layout (Subtitle right below title, Graduation Cap emblem) */
    function polishLoginLayout() {
        var $header = $(".t-Login-header").first();
        var $title = $header.find(".t-Login-title").first();
        var $sub = $(".koku-login-sub").first();
        if ($header.length && $sub.length) {
            if ($title.length) {
                $title.after($sub);
            } else {
                $header.append($sub);
            }
        }
        if ($header.length && !$header.find(".t-Login-logo").length) {
            var logo = document.createElement("span");
            logo.className = "t-Login-logo";
            logo.setAttribute("aria-hidden", "true");
            $header.prepend(logo);
        }
    }

    /* 8. Global Search Modal Popup UX (Ctrl+K + Enter Submit + Top-Window Navigation) */
    function wireGlobalSearchModal() {
        /* Ctrl+K / Cmd+K opens the top-bar Carian modal popup from anywhere */
        $(document).on("keydown.kokuGlobalSearch", function (e) {
            if ((e.ctrlKey || e.metaKey) && String(e.key || "").toLowerCase() === "k") {
                var $trigger = $(".koku-nav-search").first();
                if (!$trigger.length) {
                    try {
                        if (window.top && window.top !== window && window.top.apex && window.top.apex.jQuery) {
                            $trigger = window.top.apex.jQuery(".koku-nav-search").first();
                        }
                    } catch (err) {
                        /* ignore */
                    }
                }
                if ($trigger.length) {
                    e.preventDefault();
                    $trigger.trigger("click");
                }
            }
        });

        /* Inside Page 104 Search Modal: Enter triggers Cari refresh */
        $(document).on("keydown.kokuSearchEnter", "#P104_SEARCH", function (e) {
            if (e.key === "Enter") {
                e.preventDefault();
                var $btn = $(".koku-btn-cari").first();
                if ($btn.length) {
                    $btn.trigger("click");
                }
            }
        });

        /* Inside Page 104 Search Modal: normal page result links navigate top window cleanly */
        $(document).on("click.kokuSearchLink", "table.a-IRR-table td a", function (e) {
            if (!document.getElementById("P104_SEARCH")) {
                return;
            }
            var rawHref = this.getAttribute("href") || "";
            if (!rawHref || rawHref.charAt(0) === "#" || rawHref.toLowerCase().indexOf("javascript:") === 0) {
                /* Let modal dialogs (#action$a-dialog-open or javascript:apex.navigation.dialog) behave natively */
                return;
            }
            if (window.top && window.top !== window) {
                e.preventDefault();
                window.top.location.href = this.href;
            }
        });
    }

    /* Keep modal iframes in sync with localStorage changes */
    window.addEventListener("storage", function (e) {
        if (e.key === THEME_KEY) {
            document.documentElement.classList.toggle("koku-dark", e.newValue === "dark");
            refreshCharts();
        } else if (e.key === LANG_KEY) {
            applyLanguage(e.newValue === "en" ? "en" : "bm");
        }
    });

    $(function () {
        mountHeaderControls();
        polishLoginLayout();
        wireGlobalSearchModal();
        decorateAllIrs(document);
        applyLanguage(getLang());
    });

    $(document).on("apexafterrefresh", function (event) {
        decorateAllIrs(event.target);
        applyLanguage(getLang());
    });

    /* Re-translate dynamically rendered APEX popup menus (profile dropdown, actions menu) */
    $(document).on("click", ".t-NavigationBar-item, .a-IRR-button--actions", function () {
        window.setTimeout(function () {
            applyLanguage(getLang());
        }, 40);
    });
})(apex.jQuery);
