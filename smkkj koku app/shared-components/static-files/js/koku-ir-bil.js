(function ($) {
    "use strict";

    function renumberIrContainer($container) {
        var $cells = $container.find("table.a-IRR-table tbody tr:not(.a-IRR-aggRow) td.koku-bil-col");
        if (!$cells.length) {
            return;
        }

        var startIndex = 1;
        var labelText = $container.find(".a-IRR-pagination-label").first().text().trim();
        var match = labelText.match(/(\d[\d,]*)\s*[-\u2013]/);
        if (match) {
            var parsed = parseInt(match[1].replace(/,/g, ""), 10);
            if (!isNaN(parsed) && parsed > 0) {
                startIndex = parsed;
            }
        }

        $cells.each(function (idx) {
            $(this).text(String(startIndex + idx));
        });
    }

    function renumberAllIrs(context) {
        var $ctx = context ? $(context) : $(document);
        var $irs = $ctx.find(".a-IRR");
        if ($irs.length) {
            $irs.each(function () {
                renumberIrContainer($(this));
            });
        } else {
            var $closest = $ctx.closest(".a-IRR");
            if ($closest.length) {
                renumberIrContainer($closest);
            } else {
                renumberIrContainer($ctx);
            }
        }
    }

    $(function () {
        renumberAllIrs(document);
    });

    $(document).on("apexafterrefresh", function (event) {
        renumberAllIrs(event.target);
    });
})(apex.jQuery);
