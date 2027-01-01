(function ($) {
    "use strict";

    var THEME_KEY = "koku-theme-mode";
    var IC_REGEX = /^\d{6}-\d{2}-\d{4}$/;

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

    /* 1. Restore theme immediately to prevent light/dark flash */
    try {
        if (window.localStorage.getItem(THEME_KEY) === "dark") {
            document.documentElement.classList.add("koku-dark");
        }
    } catch (e) {
        /* ignore storage restrictions */
    }

    function isDarkMode() {
        return document.documentElement.classList.contains("koku-dark");
    }

    /* 2. Oracle JET Chart Theme Helper (SPDK SMKKJ Palette) */
    window.kokuInitChart = function (options, variant) {
        var dark = isDarkMode();
        var textPrimary = dark ? "#dce5ef" : "#1f2d3d";
        var textSecondary = dark ? "#9eb2c7" : "#4e637a";
        var gridColor = dark ? "rgba(128,170,211,0.20)" : "rgba(71,94,119,0.14)";

        var palette = variant === "status"
            ? (dark ? ["#6f9cc4", "#97b4cf", "#c97b7b"] : ["#355c82", "#739dc4", "#c97171"])
            : (dark
                ? ["#7ba6cc", "#7db0bd", "#9ba8cf", "#79b39f", "#c9a37b", "#c97b7b"]
                : ["#355c82", "#2b7a78", "#5b5ea6", "#739dc4", "#2e7d5b", "#b0652d", "#c97171"]);

        options.styleDefaults = $.extend(true, {}, options.styleDefaults, {
            colors: palette,
            dataLabelStyle: {
                fontFamily: "Plus Jakarta Sans, sans-serif",
                fontSize: "12px",
                fontWeight: "600",
                color: textPrimary
            }
        });

        options.legend = $.extend(true, {}, options.legend, {
            textStyle: {
                fontFamily: "Plus Jakarta Sans, sans-serif",
                fontSize: "12px",
                color: textSecondary
            }
        });

        if (variant === "pie" || variant === "status") {
            options.pieCenter = options.pieCenter || {};
            options.styleDefaults.sliceLabelPosition = "outsideSlice";
            options.styleDefaults.maxInnerRadius = 0;
        } else {
            options.xAxis = $.extend(true, {}, options.xAxis, {
                tickLabel: { style: { fontFamily: "Plus Jakarta Sans, sans-serif", fontSize: "11.5px", color: textSecondary } },
                axisLine: { lineColor: gridColor }
            });
            options.yAxis = $.extend(true, {}, options.yAxis, {
                tickLabel: { style: { fontFamily: "JetBrains Mono, monospace", fontSize: "11.5px", color: textSecondary } },
                majorTick: { lineColor: gridColor }
            });
        }

        options.dataFilter = function (data) {
            if (data && Array.isArray(data.series)) {
                data.series.forEach(function (s, idx) {
                    if (!s.color) {
                        s.color = palette[idx % palette.length];
                    }
                    if (s.items && Array.isArray(s.items) && (variant === "pie" || variant === "status")) {
                        s.items.forEach(function (it, i) {
                            it.color = palette[i % palette.length];
                        });
                    }
                });
            }
            return data;
        };

        return options;
    };

    /* 3. Safe DOM-only Pill Badges & Tabular-Nums in Interactive Reports */
    function decorateIrContainer($container) {
        $container.find("table.a-IRR-table tbody tr:not(.a-IRR-aggRow) td").each(function () {
            var td = this;
            if (td.classList.contains("koku-bil-col")) {
                return;
            }
            /* Skip cells with interactive children (links, buttons, inputs) or already decorated */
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

    /* 4. Inject Top-Bar Light/Dark Mode Toggle Pill */
    function updateToggleIcon(btn) {
        var dark = isDarkMode();
        btn.textContent = "";
        var icon = document.createElement("span");
        icon.className = dark ? "fa fa-sun-o" : "fa fa-moon-o";
        icon.setAttribute("aria-hidden", "true");
        btn.appendChild(icon);
        btn.setAttribute("title", dark ? "Tukar ke Mod Cerah" : "Tukar ke Mod Gelap");
        btn.setAttribute("aria-label", dark ? "Tukar ke Mod Cerah" : "Tukar ke Mod Gelap");
    }

    function refreshCharts() {
        $(".koku-chart-region [id$='_jet']").each(function () {
            try {
                if (typeof $(this).ojChart === "function") {
                    $(this).ojChart("refresh");
                }
            } catch (e) {
                /* ignore charts not yet initialized */
            }
        });
    }

    function mountThemeToggle() {
        var $navBar = $(".t-NavigationBar").first();
        if (!$navBar.length || $navBar.find(".koku-theme-toggle").length) {
            return;
        }
        var li = document.createElement("li");
        li.className = "t-NavigationBar-item";
        var btn = document.createElement("button");
        btn.type = "button";
        btn.className = "koku-theme-toggle";
        updateToggleIcon(btn);

        btn.addEventListener("click", function () {
            var nowDark = document.documentElement.classList.toggle("koku-dark");
            try {
                window.localStorage.setItem(THEME_KEY, nowDark ? "dark" : "light");
            } catch (e) {
                /* ignore storage restrictions */
            }
            updateToggleIcon(btn);
            /* Refresh JET charts so colors/labels match the new theme */
            refreshCharts();
        });

        li.appendChild(btn);
        var $userItem = $navBar.find(".has-username").closest(".t-NavigationBar-item");
        if ($userItem.length) {
            $userItem.before(li);
        } else {
            $navBar.append(li);
        }
    }

    $(function () {
        mountThemeToggle();
        decorateAllIrs(document);
    });

    $(document).on("apexafterrefresh", function (event) {
        decorateAllIrs(event.target);
    });
})(apex.jQuery);
