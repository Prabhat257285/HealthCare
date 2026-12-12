(function () {
    'use strict';

    function ready(callback) {
        if (document.readyState === 'loading') {
            document.addEventListener('DOMContentLoaded', callback);
        } else {
            callback();
        }
    }

    ready(function () {
        var search = document.getElementById('recordSearch');
        var table = document.getElementById('recordsTable');
        var count = document.getElementById('visibleRecordCount');

        if (search && table && table.tBodies.length) {
            var dataRows = Array.prototype.filter.call(table.tBodies[0].rows, function (row) {
                return !row.classList.contains('operation-empty-row');
            });

            function filterRows() {
                var term = search.value.trim().toLocaleLowerCase();
                var visible = 0;
                dataRows.forEach(function (row) {
                    var match = row.textContent.toLocaleLowerCase().indexOf(term) !== -1;
                    row.hidden = !match;
                    if (match) visible++;
                });
                if (count) count.textContent = visible;

                var empty = table.querySelector('.search-empty-row');
                if (term && visible === 0 && dataRows.length) {
                    if (!empty) {
                        empty = document.createElement('tr');
                        empty.className = 'search-empty-row';
                        var cell = document.createElement('td');
                        cell.colSpan = table.tHead.rows[0].cells.length;
                        cell.className = 'search-empty-message';
                        cell.textContent = 'No matching records found. Try a different search.';
                        empty.appendChild(cell);
                        table.tBodies[0].appendChild(empty);
                    }
                } else if (empty) {
                    empty.remove();
                }
            }

            search.addEventListener('input', filterRows);
        }

        document.querySelectorAll('form.operation-form, form.inline-status').forEach(function (form) {
            form.addEventListener('submit', function (event) {
                if (!form.checkValidity()) return;
                var button = form.querySelector('button[type="submit"]');
                if (!button || button.disabled) {
                    event.preventDefault();
                    return;
                }
                button.disabled = true;
                button.classList.add('is-loading');
                button.setAttribute('aria-busy', 'true');
                button.innerHTML = form.classList.contains('inline-status')
                    ? '<i class="fa-solid fa-circle-notch fa-spin"></i>'
                    : '<i class="fa-solid fa-circle-notch fa-spin"></i> Saving';
            });
        });

        var sidebar = document.getElementById('appSidebar');
        var menuButton = document.getElementById('mobileMenuToggle');
        if (sidebar && menuButton) {
            var scrim = document.createElement('button');
            scrim.type = 'button';
            scrim.className = 'sidebar-scrim';
            scrim.setAttribute('aria-label', 'Close navigation menu');
            document.body.appendChild(scrim);

            function setMenu(open) {
                sidebar.classList.toggle('is-open', open);
                scrim.classList.toggle('is-visible', open);
                menuButton.setAttribute('aria-expanded', open ? 'true' : 'false');
                document.body.classList.toggle('menu-open', open);
            }

            menuButton.addEventListener('click', function () {
                setMenu(!sidebar.classList.contains('is-open'));
            });
            scrim.addEventListener('click', function () { setMenu(false); });
            sidebar.querySelectorAll('.side-link').forEach(function (link) {
                link.addEventListener('click', function () { setMenu(false); });
            });
            document.addEventListener('keydown', function (event) {
                if (event.key === 'Escape') setMenu(false);
            });
            window.addEventListener('resize', function () {
                if (window.innerWidth > 700) setMenu(false);
            });
        }
    });
}());
