# frozen_string_literal: true

# backtick_javascript: true

module View
  module Game
    module MapGestures
      MIN_ZOOM = 0.05
      MAX_ZOOM = 4
      DRAG_THRESHOLD = 5
      COMMIT_DELAY_MS = 250

      %x{
      Opal.global.mapGestures = (function() {
        var EPS = 1e-4;
        function isMac() { return /Mac|iPhone|iPad/.test(navigator.platform || navigator.userAgent); }
        function clamp(z) { return Math.min(#{MAX_ZOOM}, Math.max(#{MIN_ZOOM}, z)); }
        function mid(e) {
          var a = e.touches[0], b = e.touches[1];
          return { x: (a.clientX + b.clientX) / 2, y: (a.clientY + b.clientY) / 2 };
        }
        function dist(e) {
          var a = e.touches[0], b = e.touches[1];
          return Math.hypot(a.clientX - b.clientX, a.clientY - b.clientY);
        }
        function svgOf(el) { return el.querySelector('svg#map'); }
        function readBase(el, s) {
          var svg = svgOf(el);
          if (!svg) { s.base = null; return; }
          var g = svg.firstElementChild;
          var t = g.getAttribute('transform') || '';
          var at = t.indexOf('scale');
          s.base = { svg: svg, g: g, w: parseFloat(svg.getAttribute('width')),
                     h: parseFloat(svg.getAttribute('height')), sc: at === -1 ? 1 : parseFloat(t.slice(at + 6)) };
        }
        function scaleOverlays(el, r) {
          var svg = svgOf(el);
          for (var i = 0; i < el.children.length; i++) {
            var c = el.children[i];
            if (c === svg) continue;
            if (Math.abs(r - 1) < EPS) {
              c.style.transform = '';
              continue;
            }
            var left = parseFloat(c.style.left) || 0, top = parseFloat(c.style.top) || 0;
            c.style.transformOrigin = '0 0';
            c.style.transform = 'translate(' + left * (r - 1) + 'px, ' + top * (r - 1) + 'px) scale(' + r + ')';
          }
        }

        function attach(el, commit, zoom) {
          var s = el.__mg = { rendered: zoom, live: zoom, commit: commit, vx: 0, vy: 0, cx: 0, cy: 0,
                              active: false, touch: false, gesture: false, drag: null, suppressClick: false,
                              timer: null, base: null };
          s.fitZoom = function() {
            var b = s.base;
            if (!b) return #{MIN_ZOOM};
            var w1 = b.w / s.rendered, h1 = b.h / s.rendered;
            return Math.min(document.documentElement.clientWidth / w1, window.innerHeight / h1) * 0.998;
          };
          readBase(el, s);
          s.setViewAnchor = function(clientX, clientY) {
            s.vx = clientX;
            s.vy = clientY;
          };
          s.setAnchor = function(clientX, clientY) {
            s.setViewAnchor(clientX, clientY);
            var r = el.getBoundingClientRect();
            s.cx = (el.scrollLeft + clientX - r.left) / s.live;
            s.cy = (clientY - r.top) / s.live;
          };
          s.applyScroll = function() {
            var r = el.getBoundingClientRect();
            el.scrollLeft = s.cx * s.live - (s.vx - r.left);
            window.scrollBy(0, r.top + s.cy * s.live - s.vy);
          };
          s.preview = function(z) {
            z = Math.max(clamp(z), s.fitZoom());
            var b = s.base;
            if (!b) return;
            var r = z / s.rendered;
            b.svg.setAttribute('width', b.w * r);
            b.svg.setAttribute('height', b.h * r);
            b.g.setAttribute('transform', 'scale(' + (b.sc * r) + ')');
            s.live = z;
            s.active = true;
            scaleOverlays(el, z / s.rendered);
            s.applyScroll();
            s.scheduleCommit();
          };
          s.scheduleCommit = function() {
            clearTimeout(s.timer);
            s.timer = setTimeout(s.commitNow, #{COMMIT_DELAY_MS});
          };
          s.commitNow = function() {
            clearTimeout(s.timer);
            if (s.touch || s.gesture) return;
            if (Math.abs(s.live - s.rendered) < EPS) {
              s.active = false;
              scaleOverlays(el, 1);
              return;
            }
            s.commit(s.live);
          };

          s.showHint = function() {
            var hint = s.hint;
            if (!hint) {
              hint = s.hint = document.createElement('div');
              var st = hint.style;
              st.position = 'fixed';
              st.pointerEvents = 'none';
              st.background = 'rgba(0, 0, 0, 0.7)';
              st.color = '#fff';
              st.padding = '0.6rem 1.2rem';
              st.borderRadius = '6px';
              st.fontSize = '18px';
              st.zIndex = '1000';
              st.transform = 'translate(-50%, -50%)';
              st.transition = 'opacity 0.3s';
              st.opacity = '0';
              hint.textContent = isMac() ? 'Hold ⌘ and scroll to zoom the map' : 'Hold Ctrl and scroll to zoom the map';
              document.body.appendChild(hint);
            }
            var r = el.getBoundingClientRect();
            var top = Math.max(r.top, 0), bottom = Math.min(r.bottom, window.innerHeight);
            hint.style.left = (r.left + r.width / 2) + 'px';
            hint.style.top = ((top + bottom) / 2) + 'px';
            hint.style.opacity = '1';
            clearTimeout(s.hintTimer);
            s.hintTimer = setTimeout(function() { hint.style.opacity = '0'; }, 1200);
          };

          el.addEventListener('wheel', function(e) {
            if (!(e.ctrlKey || e.metaKey)) {
              if (Math.abs(e.deltaY) > Math.abs(e.deltaX)) s.showHint();
              return;
            }
            e.preventDefault();
            var unit = e.deltaMode === 1 ? 33 : (e.deltaMode === 2 ? window.innerHeight : 1);
            s.setAnchor(e.clientX, e.clientY);
            var d = Math.max(-40, Math.min(40, e.deltaY * unit));
            s.preview(s.live * Math.exp(-d * 0.005));
          }, { passive: false });

          el.addEventListener('gesturestart', function(e) {
            e.preventDefault();
            if (s.touch) return;
            s.gesture = true;
            s.gStart = s.live;
            s.setAnchor(e.clientX, e.clientY);
          }, { passive: false });
          el.addEventListener('gesturechange', function(e) {
            e.preventDefault();
            if (s.touch || !s.gesture) return;
            s.setAnchor(e.clientX, e.clientY);
            s.preview(s.gStart * e.scale);
          }, { passive: false });
          el.addEventListener('gestureend', function(e) {
            e.preventDefault();
            if (!s.gesture) return;
            s.gesture = false;
            s.commitNow();
          }, { passive: false });

          el.addEventListener('touchstart', function(e) {
            if (e.touches.length !== 2) return;
            e.preventDefault();
            s.touch = true;
            s.tDist = dist(e);
            s.tStart = s.live;
            var m = mid(e);
            s.setAnchor(m.x, m.y);
          }, { passive: false });
          el.addEventListener('touchmove', function(e) {
            if (!s.touch || e.touches.length !== 2) return;
            e.preventDefault();
            var m = mid(e);
            s.setViewAnchor(m.x, m.y);
            s.preview(s.tStart * dist(e) / s.tDist);
          }, { passive: false });
          function touchEnd(e) {
            if (!s.touch || e.touches.length >= 2) return;
            s.touch = false;
            s.commitNow();
          }
          el.addEventListener('touchend', touchEnd);
          el.addEventListener('touchcancel', touchEnd);

          el.addEventListener('mousedown', function(e) {
            if (e.button !== 0) return;
            var tag = (e.target.tagName || '').toLowerCase();
            if (['input', 'textarea', 'select', 'button'].indexOf(tag) === -1) e.preventDefault();
          });
          el.addEventListener('pointerdown', function(e) {
            if (e.pointerType !== 'mouse' || e.button !== 0) return;
            s.drag = { x: e.clientX, y: e.clientY, sl: el.scrollLeft, sy: window.scrollY, moved: false };
          });
          el.addEventListener('pointermove', function(e) {
            var d = s.drag;
            if (!d) return;
            var dx = e.clientX - d.x, dy = e.clientY - d.y;
            if (!d.moved) {
              if (Math.hypot(dx, dy) < #{DRAG_THRESHOLD}) return;
              d.moved = true;
              el.setPointerCapture(e.pointerId);
              el.style.cursor = 'grabbing';
            }
            el.scrollLeft = d.sl - dx;
            window.scrollTo(window.scrollX, d.sy - dy);
          });
          function pointerEnd() {
            if (s.drag && s.drag.moved) {
              s.suppressClick = true;
              setTimeout(function() { s.suppressClick = false; }, 0);
              el.style.cursor = '';
            }
            s.drag = null;
          }
          el.addEventListener('pointerup', pointerEnd);
          el.addEventListener('pointercancel', pointerEnd);
          el.addEventListener('click', function(e) {
            if (!s.suppressClick) return;
            s.suppressClick = false;
            e.stopPropagation();
            e.preventDefault();
          }, true);
        }

        function patched(el, commit, zoom) {
          var s = el.__mg;
          if (!s) return;
          s.commit = commit;
          var previous = s.rendered;
          s.rendered = zoom;
          readBase(el, s);
          if (s.active) {
            var live = s.live;
            s.live = zoom;
            if (Math.abs(live - zoom) < EPS && !s.touch && !s.gesture) {
              s.active = false;
              scaleOverlays(el, 1);
              s.applyScroll();
            } else {
              s.preview(live);
            }
          } else if (Math.abs(zoom - previous) > EPS) {
            s.live = zoom;
            var r = el.getBoundingClientRect();
            var w = el.clientWidth / 2;
            var vy = Math.max(r.top, window.innerHeight / 2);
            el.scrollLeft = (el.scrollLeft + w) / previous * zoom - w;
            window.scrollBy(0, r.top + (vy - r.top) / previous * zoom - vy);
          }
        }

        return { attach: attach, patched: patched };
      })();
      }

      def self.hooks(zoom, commit)
        {
          insert: ->(vnode) { `Opal.global.mapGestures.attach(#{vnode}.elm, #{commit}, #{zoom})` },
          postpatch: ->(_old, vnode) { `Opal.global.mapGestures.patched(#{vnode}.elm, #{commit}, #{zoom})` },
        }
      end
    end
  end
end
