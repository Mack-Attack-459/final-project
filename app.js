/* Connects the static gallery pages to the PHP/MySQL API in /api. */
(() => {
  const escapeHTML = (value = "") => String(value).replace(/[&<>"']/g, char => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" })[char]);
  const roomLabel = value => escapeHTML(/^\d/.test(String(value)) ? `Room ${value}` : value);
  const money = value => value == null || value === "" ? "Not for sale" : `$${Number(value).toFixed(2)}`;
  const mediumClass = medium => /photo|photograph|camera/i.test(medium) ? "photo" : /paint|acrylic|oil|watercolou?r|gouache|tempera/i.test(medium) ? "painting" : "other";
  const statusClass = status => status === "Sold" ? "sold" : status === "Not for Sale" ? "unavailable" : "available";
  function setupImageFallbacks(root = document) {
    root.querySelectorAll("img:not([data-fallback-bound])").forEach(image => {
      image.dataset.fallbackBound = "true";
      const fallback = () => {
        const fallbackSource = image.dataset.fallbackSrc || "assets/bloom.png";
        if (image.src.endsWith(`/${fallbackSource}`)) return;
        image.src = fallbackSource;
      };
      image.addEventListener("error", fallback);
      if (image.complete && image.naturalWidth === 0) fallback();
    });
  }
  let activeUser = null;

  async function api(path, options = {}) {
    const response = await fetch(`api/${path}`, {
      credentials: "same-origin",
      ...options,
      headers: { "Content-Type": "application/json", ...(options.headers || {}) },
    });
    let data;
    try { data = await response.json(); }
    catch { throw new Error("The PHP API did not return JSON. Start the PHP server to use the connected features."); }
    if (!response.ok) {
      const error = new Error(data.error || `Request failed (${response.status}).`);
      error.status = response.status;
      throw error;
    }
    return data;
  }

  const request = (path, body, method = "POST") => api(path, { method, body: JSON.stringify(body) });
  async function formRequest(form, path, payload) {
    const buttons = [...form.querySelectorAll('button:not([type="button"])')];
    form.setAttribute("aria-busy", "true");
    buttons.forEach(button => { button.disabled = true; button.setAttribute("aria-busy", "true"); });
    try { return await request(path, payload); }
    finally {
      form.removeAttribute("aria-busy");
      buttons.forEach(button => { button.disabled = false; button.removeAttribute("aria-busy"); });
    }
  }

  const setMessage = (form, text, isError = false) => {
    const target = form.querySelector(".form-message");
    if (!target) return;
    target.textContent = text;
    target.classList.toggle("error", isError);
  };
  const reportBackendIssue = error => {
    console.warn("Campus Artwork Exhibit API:", error.message);
    const main = document.querySelector("main");
    if (!main || main.querySelector(".backend-notice")) return;
    const notice = document.createElement("p");
    notice.className = "notice backend-notice";
    notice.setAttribute("role", "status");
    notice.textContent = "Live database features are unavailable. Start PHP and MySQL using the README setup steps.";
    main.prepend(notice);
  };

  function updateNavigation() {
    document.querySelectorAll('.header > a[href="account.html"]').forEach(link => {
      link.textContent = activeUser ? `Hi, ${activeUser.first_name}` : "My account";
      link.setAttribute("aria-label", activeUser ? `Account for ${activeUser.first_name}` : "My account");
    });
    if (activeUser) {
      document.querySelectorAll('.hero a[href="sign-in.html"]').forEach(link => {
        link.href = activeUser.role === "Artist" ? "studio.html" : activeUser.role === "Administrator" ? "admin.html" : "account.html";
        link.textContent = activeUser.role === "Artist" ? "Visit your studio" : activeUser.role === "Administrator" ? "Gallery admin" : "Your account";
      });
    }
    const header = document.querySelector(".header");
    if (activeUser?.role === "Administrator" && header && !header.querySelector(".admin-link")) {
      const link = document.createElement("a");
      link.className = "pill admin-link";
      link.href = "admin.html";
      link.textContent = "Gallery admin";
      header.append(link);
    } else if (activeUser?.role !== "Administrator") header?.querySelector(".admin-link")?.remove();
    if (activeUser?.role === "Artist" && header && !header.querySelector(".studio-link")) {
      const link = document.createElement("a");
      link.className = "pill studio-link";
      link.href = "studio.html";
      link.textContent = "My studio";
      header.append(link);
    }
  }

  function authForms() {
    const next = new URLSearchParams(location.search).get("next");
    if (next && /^artwork\.html\?id=[1-9]\d*$/.test(next)) {
      document.querySelectorAll(".form-switch").forEach(link => { link.href += `?next=${encodeURIComponent(next)}`; });
    }
    document.addEventListener("submit", event => {
      if (event.target.getAttribute("aria-busy") === "true") {
        event.preventDefault();
        event.stopImmediatePropagation();
      }
    }, true);
    const signup = document.querySelector('[data-form="signup"]');
    signup?.addEventListener("submit", async event => {
      event.preventDefault();
      const data = new FormData(signup);
      try {
        const result = await formRequest(signup, "auth.php", {
          action: "signup", firstName: data.get("firstName"), lastName: data.get("lastName"),
          email: data.get("email"), password: data.get("password"), role: data.get("role")
        });
        activeUser = result.user;
        const next = new URLSearchParams(location.search).get("next");
        location.href = activeUser.role === "Customer" && next && /^artwork\.html\?id=[1-9]\d*$/.test(next) ? next : activeUser.role === "Artist" ? "studio.html" : activeUser.role === "Administrator" ? "admin.html" : "account.html";
      } catch (error) { setMessage(signup, error.message, true); }
    });

    const signin = document.querySelector('[data-form="signin"]');
    signin?.addEventListener("submit", async event => {
      event.preventDefault();
      const data = new FormData(signin);
      try {
        const result = await formRequest(signin, "auth.php", { action: "signin", email: data.get("email"), password: data.get("password") });
        activeUser = result.user;
        const next = new URLSearchParams(location.search).get("next");
        location.href = activeUser.role === "Customer" && next && /^artwork\.html\?id=[1-9]\d*$/.test(next) ? next : activeUser.role === "Artist" ? "studio.html" : activeUser.role === "Administrator" ? "admin.html" : "account.html";
      } catch (error) { setMessage(signin, error.message, true); }
    });

    document.addEventListener("click", async event => {
      if (!event.target.closest("[data-signout]")) return;
      event.preventDefault();
      try { await request("auth.php", { action: "signout" }); }
      catch (error) { reportBackendIssue(error); return; }
      location.href = "index.html";
    });
  }

  async function loadProfile() {
    try {
      const result = await api("profile.php", { method: "GET" });
      activeUser = result.user;
      return result.user;
    } catch (error) {
      if (!(error.message === "Please sign in first.")) reportBackendIssue(error);
      return null;
    }
  }

  async function profileForm() {
    const form = document.querySelector('[data-form="profile"]');
    if (!form) return;
    const user = activeUser || await loadProfile();
    if (!user || user.role !== "Artist") { location.href = "sign-in.html"; return; }
    const profile = user.profile || {};
    const preview = form.querySelector('a[href="artists.html"]');
    if (preview) preview.href = `artists.html#database-artist-${Number(user.profile.artist_id)}`;
    form.elements.displayName.value = profile.display_name || `${user.first_name} ${user.last_name}`;
    form.elements.medium.value = profile.art_medium || "";
    form.elements.photoUrl.value = profile.profile_photo_url || "";
    form.elements.biography.value = profile.biography || "";
    form.addEventListener("submit", async event => {
      event.preventDefault();
      try {
        await formRequest(form, "profile.php", {
          firstName: user.first_name, lastName: user.last_name, email: user.email,
          displayName: form.elements.displayName.value.trim(), medium: form.elements.medium.value.trim(),
          photoUrl: form.elements.photoUrl.value.trim(), biography: form.elements.biography.value.trim()
        });
        setMessage(form, "Profile saved to the Campus Artwork Exhibit database.");
      } catch (error) { setMessage(form, error.message, true); }
    });
  }

  async function artworkForm() {
    const form = document.querySelector('[data-form="artwork"]');
    if (!form) return;
    const user = activeUser || await loadProfile();
    if (!user || user.role !== "Artist") { location.href = "sign-in.html"; return; }
    form.elements.year.value = new Date().getFullYear();
    form.elements.imageUrl.addEventListener("input", () => {
      if (form.elements.imageUrl.value) document.querySelector(".work-form figure .art").src = form.elements.imageUrl.value;
    });
    form.addEventListener("submit", async event => {
      event.preventDefault();
      const data = new FormData(form);
      try {
        await formRequest(form, "artworks.php", {
          title: data.get("title"), imageUrl: data.get("imageUrl"), medium: data.get("medium"),
          year: data.get("year"), price: data.get("price"), description: data.get("description"), availability: data.get("availability")
        });
        location.href = "studio.html?added=1";
      } catch (error) { setMessage(form, error.message, true); }
    });
  }

  function artworkCard(item, allowDelete = false) {
    const status = String(item.availability || "Available");
    const price = status === "Available" && item.price != null ? `${money(item.price)} · Available` : status;
    return `<article class="art-card ${mediumClass(item.medium)} ${statusClass(status)}" data-db-art="${Number(item.id)}"><a href="artwork.html?id=${Number(item.id)}"><img class="art" src="${escapeHTML(item.imageUrl)}" alt="Artwork: ${escapeHTML(item.title)}" loading="lazy"><h3>${escapeHTML(item.title)}</h3></a><p>${escapeHTML(item.artistName)}</p><p>${escapeHTML(price)}</p>${allowDelete === true && Number(item.ownerId) === Number(activeUser?.account_id) ? `<button class="pill delete-artwork" type="button" data-delete-artwork="${Number(item.id)}" data-title="${escapeHTML(item.title)}">Delete artwork</button><p class="form-message" role="status"></p>` : ""}</article>`;
  }

  function bindCollectionFilters() {
    const collection = document.querySelector(".collection");
    if (!collection) return;
    const grid = collection.querySelector(".art-grid");
    let latestRequest = 0;
    const apply = async () => {
      const medium = collection.querySelector('input[name="medium"]:checked')?.value || "all";
      const availability = collection.querySelector(".collection-meta select")?.value || "any";
      const requestNumber = ++latestRequest;
      const params = new URLSearchParams({ medium, availability });
      const count = collection.querySelector(".count");
      if (count) count.textContent = "Loading artworks…";
      if (grid) grid.setAttribute("aria-busy", "true");
      try {
        // Each filter change requests fresh matching rows from the PHP/MySQL backend.
        const result = await api(`artworks.php?${params.toString()}`, { method: "GET" });
        if (requestNumber !== latestRequest) return;
        grid.innerHTML = result.artworks.map(artworkCard).join("") + '<p class="empty" hidden>No artwork matches these filters.</p>';
        setupImageFallbacks(grid);
        const visible = result.artworks.length;
        if (count) count.textContent = `${visible} ${visible === 1 ? "artwork" : "artworks"}`;
      } catch (error) {
        if (requestNumber !== latestRequest) return;
        if (count) count.textContent = "Could not load artwork";
        reportBackendIssue(error);
      } finally {
        if (requestNumber === latestRequest && grid) grid.removeAttribute("aria-busy");
      }
      const empty = collection.querySelector(".empty");
      if (empty && count?.textContent !== "Could not load artwork") empty.hidden = Number.parseInt(count?.textContent || "0", 10) !== 0;
    };
    collection.querySelectorAll('input[name="medium"]').forEach(input => input.addEventListener("change", apply));
    collection.querySelector(".collection-meta select")?.addEventListener("change", apply);
    apply();
  }

  async function renderCollection() {
    const grid = document.querySelector(".collection .art-grid");
    if (!grid) return;
    bindCollectionFilters();
  }

  async function renderStudio() {
    const section = document.querySelector(".page-studio .studio");
    if (!section) return;
    const user = activeUser || await loadProfile();
    if (!user || user.role !== "Artist") { location.href = "sign-in.html"; return; }
    try {
      const result = await api("artworks.php?mine=1", { method: "GET" });
      const grid = section.querySelector(".studio-grid");
      const sale = grid.querySelector(".sale");
      grid.querySelectorAll(".art-card").forEach(card => card.remove());
      sale.hidden = true;
      const stats = section.querySelectorAll(".stat strong");
      if (stats[0]) stats[0].textContent = String(result.artworks.length);
      if (stats[1]) stats[1].textContent = String(result.stats?.exhibitions || 0);
      if (stats[2]) stats[2].textContent = String(result.stats?.sales || 0);
      document.querySelector(".intro .lead").textContent = `${user.profile.display_name} · ${user.profile.art_medium} · Morgan State`;
      if (result.artworks.length) {
        result.artworks.forEach(item => sale.insertAdjacentHTML("beforebegin", artworkCard(item, true)));
      } else {
        const empty = document.createElement("p");
        empty.className = "studio-empty";
        empty.textContent = "Your registered artwork will appear here. Start by adding your first piece.";
        grid.prepend(empty);
      }
      setupImageFallbacks(grid);
      const added = new URLSearchParams(location.search).get("added");
      if (added) {
        const notice = document.createElement("p");
        notice.className = "notice";
        notice.setAttribute("role", "status");
        notice.textContent = "Your artwork has been saved to the database and added to your studio.";
        section.prepend(notice);
        history.replaceState(null, "", "studio.html");
      }
    } catch (error) { reportBackendIssue(error); }
  }

  async function renderAccount() {
    if (!document.querySelector(".page-account")) return;
    const user = activeUser || await loadProfile();
    if (!user) { location.href = "sign-in.html"; return; }
    const receipt = sessionStorage.getItem("cae-demo-receipt");
    if (new URLSearchParams(location.search).get("purchased") && receipt) {
      try {
        const purchase = JSON.parse(receipt);
        const notice = document.createElement("p");
        notice.className = "notice";
        notice.setAttribute("role", "status");
        notice.textContent = `Demo purchase complete: ${purchase.title} · ${money(purchase.amount)} · Sale #${Number(purchase.saleId)}. No payment was charged.`;
        document.querySelector(".account").before(notice);
      } catch { /* Purchase history remains the authoritative receipt. */ }
      sessionStorage.removeItem("cae-demo-receipt");
      history.replaceState(null, "", "account.html");
    }
    document.querySelector(".page-account .intro h1").textContent = `Hello, ${user.first_name}.`;
    const section = document.querySelector(".account > section");
    const customer = user.profile || {};
    section.innerHTML = `<form method="post" class="form" data-form="contact"><h2>Account profile</h2><div class="account-photo-preview"></div><label for="account-photo-url">Profile picture URL (optional)<input type="url" id="account-photo-url" name="photoUrl" maxlength="2048" placeholder="https://example.com/my-photo.jpg" value="${escapeHTML(user.profile_photo_url || user.profile?.profile_photo_url || "")}"></label><small>Paste an image link to add a picture. Clear the field and save to remove it.</small><label for="email-address">Email address<input type="email" id="email-address" name="email" value="${escapeHTML(user.email)}" required></label>${user.role === "Customer" ? `<label for="phone-number">Phone number (optional)<input type="tel" id="phone-number" name="phone" maxlength="25" value="${escapeHTML(customer.phone_number || "")}"></label>` : ""}<div class="actions"><button class="pill solid">Save details</button><a class="pill" href="index.html" data-signout>Sign out</a></div><p class="form-message" role="status" aria-live="polite"></p></form>`;
    bindPhotoPreview(section);
    section.querySelector("form").addEventListener("submit", async event => {
      event.preventDefault();
      const form = event.currentTarget;
      try {
        await formRequest(form, "profile.php", { firstName: user.first_name, lastName: user.last_name, email: form.elements.email.value, phone: form.elements.phone?.value || "", photoUrl: form.elements.photoUrl.value.trim() });
        user.email = form.elements.email.value.trim();
        user.profile_photo_url = form.elements.photoUrl.value.trim();
        setMessage(form, "Your contact details were saved.");
        updateNavigation();
      } catch (error) { setMessage(form, error.message, true); }
    });
    document.querySelectorAll("#purchases article.purchase").forEach(card => card.remove());
    const note = document.querySelector("#purchases > p");
    if (user.role === "Customer") {
      try {
        const result = await api("purchases.php", { method: "GET" });
        result.purchases.forEach(purchase => {
          const article = document.createElement("article");
          article.className = "panel purchase";
          article.innerHTML = `<img class="art" src="${escapeHTML(purchase.imageUrl)}" alt="Artwork: ${escapeHTML(purchase.artworkTitle)}"><div><h3>${escapeHTML(purchase.artworkTitle)}</h3><p>${escapeHTML(purchase.artistName)}</p><p>${money(purchase.amount)} · ${escapeHTML(purchase.status)}</p><p>${escapeHTML(purchase.saleDate)} · Sale #${Number(purchase.id)}</p></div>`;
          note?.before(article);
          setupImageFallbacks(article);
        });
        if (note) note.textContent = result.purchases.length ? "Your recorded purchases." : "No purchases have been recorded for this account yet.";
      } catch (error) { if (note) note.textContent = error.message; }
    } else if (note) note.textContent = user.role === "Artist" ? "Purchases appear here once the gallery records a completed sale." : "Purchase history is available to customer accounts.";
  }

  function artistPhoto(artist) {
    const hasPhoto = artist.photoUrl && !/^https?:\/\/example\.edu\//i.test(artist.photoUrl);
    return `<div class="profile-photo" aria-label="Profile picture for ${escapeHTML(artist.displayName)}"><span>Profile picture</span>${hasPhoto ? `<img src="${escapeHTML(artist.photoUrl)}" alt="${escapeHTML(artist.displayName)}">` : ""}</div>`;
  }

  function bindPhotoPreview(root) {
    const input = root.querySelector('[name="photoUrl"]');
    const target = root.querySelector(".account-photo-preview");
    if (!input || !target) return;
    const update = () => {
      target.innerHTML = artistPhoto({ displayName: activeUser.first_name, photoUrl: input.value.trim() });
      target.querySelector("img")?.addEventListener("error", event => event.currentTarget.remove(), { once: true });
    };
    input.addEventListener("input", update);
    update();
  }

  function bindArtworkDeletion() {
    document.addEventListener("click", async event => {
      const button = event.target.closest("[data-delete-artwork]");
      if (!button || button.disabled) return;
      if (!window.confirm(`Delete “${button.dataset.title}”? This permanently removes the artwork and its exhibition placements. Artwork with a recorded sale cannot be deleted.`)) return;
      button.disabled = true;
      try {
        await request("artworks.php", { artworkId: Number(button.dataset.deleteArtwork) }, "DELETE");
        location.reload();
      } catch (error) {
        setMessage(button.closest(".art-card"), error.message, true);
        button.disabled = false;
      }
    });
  }

  async function renderArtists() {
    const list = document.querySelector(".artist-list");
    if (!list) return;
    try {
      const [artistResult, artworkResult] = await Promise.all([api("artists.php"), api("artworks.php")]);
      const artists = artistResult.artists;
      const root = document.querySelector(".artists");
      root.innerHTML = `<div class="artist-search"><label for="artist-search">Find an artist</label><input type="search" id="artist-search" placeholder="Search by name or artwork type…" autocomplete="off"><p class="artist-search-count" role="status" aria-live="polite"></p></div><div class="artist-list"><div class="artist-labels" aria-hidden="true"><span>ARTIST</span><span>ARTWORK TYPE</span></div></div>`;
      const directory = root.querySelector(".artist-list");
      const rows = [];
      artists.forEach(artist => {
        const id = `database-artist-${Number(artist.id)}`;
        const row = document.createElement("div");
        row.className = "artist-row";
        row.innerHTML = `<strong>${escapeHTML(artist.displayName)}</strong><small>${escapeHTML(artist.medium)}</small><a class="pill solid" href="#${id}" aria-label="View profile for ${escapeHTML(artist.displayName)}">View profile</a>`;
        directory.append(row);
        rows.push({ row, search: `${artist.displayName} ${artist.medium}`.toLowerCase() });
        const works = artworkResult.artworks.filter(item => Number(item.artist_id) === Number(artist.id));
        const tokens = text => new Set(String(text).toLowerCase().split(/[^a-z]+/).filter(word => word.length > 2 && !["and", "the", "art", "media"].includes(word)));
        const ownTokens = tokens(`${artist.medium} ${works.map(item => item.medium).join(" ")}`);
        const similar = artists.filter(other => Number(other.id) !== Number(artist.id)).map(other => {
          const otherWorks = artworkResult.artworks.filter(item => Number(item.artist_id) === Number(other.id));
          const words = tokens(`${other.medium} ${otherWorks.map(item => item.medium).join(" ")}`);
          const score = [...words].filter(word => ownTokens.has(word)).length + (other.medium.toLowerCase() === artist.medium.toLowerCase() ? 10 : 0);
          return { ...other, score };
        }).sort((a, b) => b.score - a.score || a.displayName.localeCompare(b.displayName)).slice(0, 3);
        const profile = document.createElement("article");
        profile.id = id;
        profile.className = "artist-profile panel";
        profile.innerHTML = `<div class="profile-intro">${artistPhoto(artist)}<div><p class="eyebrow">ARTIST PROFILE</p><h2>${escapeHTML(artist.displayName)}</h2><p>${escapeHTML(artist.medium)} · Morgan State University</p><h3>About the artist</h3><p class="artist-bio">${escapeHTML(artist.biography || "This artist has not added a biography yet.")}</p><a class="pill" href="artists.html">Back to artists</a></div></div><section class="profile-works"><h3>${Number(artist.accountId) === Number(activeUser?.account_id) ? "Your artwork" : "Selected artwork"}</h3><div class="profile-work-grid">${works.length ? works.map(item => artworkCard(item, true)).join("") : "<p>No artwork listed yet.</p>"}</div></section><section class="similar-artists"><h3>Similar artists</h3><p>Discover more campus artists, with matching artwork types shown first.</p><div class="similar-grid">${similar.map(other => `<a class="similar-card panel" href="#database-artist-${Number(other.id)}">${artistPhoto(other)}<h4>${escapeHTML(other.displayName)}</h4><p>${escapeHTML(other.medium)}</p><span>View profile →</span></a>`).join("") || "<p>More artists will appear here as they join the gallery.</p>"}</div></section>`;
        root.append(profile);
        profile.querySelectorAll(".profile-photo img").forEach(image => {
          image.addEventListener("error", () => image.remove(), { once: true });
        });
        setupImageFallbacks(profile.querySelector(".profile-works"));
      });
      const empty = document.createElement("p");
      empty.className = "artist-search-empty";
      empty.textContent = "No artists found. Try a different name or artwork type.";
      directory.append(empty);
      const search = root.querySelector("#artist-search");
      const applySearch = () => {
        const query = search.value.trim().toLowerCase();
        let count = 0;
        rows.forEach(({ row, search }) => { row.hidden = !search.includes(query); if (!row.hidden) count++; });
        empty.hidden = count !== 0;
        root.querySelector(".artist-search-count").textContent = `${count} ${count === 1 ? "artist" : "artists"}`;
      };
      search.addEventListener("input", applySearch);
      applySearch();
      const showProfile = () => {
        const id = location.hash.slice(1);
        root.querySelectorAll(".artist-profile").forEach(profile => profile.classList.toggle("is-active", profile.id === id));
      };
      showProfile();
      window.addEventListener("hashchange", showProfile);
    } catch (error) { reportBackendIssue(error); }
  }

  async function renderArtworkDetail() {
    const id = new URLSearchParams(location.search).get("id");
    if (!document.querySelector(".page-artwork") || !id) return;
    const detail = document.querySelector(".detail");
    const showError = message => {
      detail.innerHTML = `<p role="alert">${escapeHTML(message)} <a class="pill" href="collection.html">Back to collection</a></p>`;
      document.querySelector(".intro h1").textContent = "Artwork unavailable";
    };
    if (!/^[1-9]\d*$/.test(id)) { showError("Artwork ID is invalid."); return; }
    try {
      const result = await api(`artworks.php?id=${encodeURIComponent(id)}`, { method: "GET" });
      const item = result.artwork;
      const image = document.querySelector(".detail > .art");
      const copy = document.querySelector(".detail-copy");
      document.querySelector(".page-artwork .intro h1").textContent = item.title;
      document.title = `${item.title} | Campus Artwork Exhibit`;
      image.src = item.imageUrl;
      image.alt = `Artwork: ${item.title}`;
      copy.querySelector(".eyebrow").textContent = item.availability.toUpperCase();
      copy.querySelector("h2").textContent = `By ${item.artistName}`;
      copy.querySelector("h2 + p").textContent = `${item.medium} · ${item.year}`;
      copy.querySelector("h3 + p").textContent = item.description;
      const sourceCredit = copy.querySelector(".source-credit");
      if (sourceCredit) {
        sourceCredit.replaceChildren();
        sourceCredit.hidden = !item.sourceUrl;
        if (item.sourceUrl) {
          const attribution = document.createElement("span");
          attribution.textContent = `${item.sourceCreator || item.artistName} · ${item.sourceCredit || item.sourceLicense || "Collection source"} `;
          const sourceLink = document.createElement("a");
          sourceLink.href = item.sourceUrl;
          sourceLink.target = "_blank";
          sourceLink.rel = "noopener noreferrer";
          sourceLink.textContent = "View source record";
          sourceCredit.append(attribution, sourceLink);
        }
      }
      const display = copy.querySelector(".display");
      display.hidden = !item.exhibitions?.length;
      if (item.exhibitions?.length) display.innerHTML = '<p class="eyebrow">ON DISPLAY</p>' + item.exhibitions.map(exhibition => `<h3><a href="exhibition.html?id=${Number(exhibition.id)}">${escapeHTML(exhibition.title)}</a></h3><p>${escapeHTML(exhibition.location)} · ${escapeHTML(exhibition.building)}, ${roomLabel(exhibition.room)} · Position ${Number(exhibition.position)}</p>`).join("");
      const exhibitionLink = copy.querySelector('.actions a[href^="exhibition.html"]');
      if (exhibitionLink) {
        exhibitionLink.hidden = !item.exhibitions?.length;
        if (item.exhibitions?.length) exhibitionLink.href = `exhibition.html?id=${Number(item.exhibitions[0].id)}`;
      }
      copy.querySelector(".asking").textContent = item.availability === "Available" ? (item.price == null ? "Price not listed" : `Asking price · ${money(item.price)}`) : item.availability;
      copy.querySelector('.actions a[href^="artists.html"]').textContent = "Meet the artist →";
      if (exhibitionLink) exhibitionLink.textContent = "View exhibition";
      copy.querySelector('.actions a[href^="artists.html"]').href = `artists.html#database-artist-${Number(item.artist_id)}`;
      setupDemoCheckout(item, copy);
      setupImageFallbacks(document.querySelector(".detail"));
    } catch (error) { showError(error.message); }
  }

  function setupDemoCheckout(item, copy) {
    if (item.availability !== "Available" || item.price == null) return;
    const checkout = document.createElement("section");
    checkout.className = "panel checkout";
    checkout.innerHTML = '<h3>Make it yours</h3><p>Demo checkout only. No payment details or real charges. Confirming records a sample sale and marks this artwork sold in the gallery database.</p>';
    if (!activeUser) {
      const next = encodeURIComponent(`artwork.html?id=${Number(item.id)}`);
      checkout.insertAdjacentHTML("beforeend", `<a class="pill solid" href="sign-in.html?next=${next}">Sign in to buy</a><p>Use a visitor / customer account.</p>`);
    } else if (activeUser.role !== "Customer") {
      checkout.insertAdjacentHTML("beforeend", '<p>Sign in with a visitor / customer account to try demo checkout.</p><a class="pill" href="account.html">Manage account</a>');
    } else {
      checkout.insertAdjacentHTML("beforeend", `<button class="pill solid" type="button" data-open-checkout>Buy artwork · ${money(item.price)}</button><dialog aria-labelledby="checkout-title"><form method="dialog"><h2 id="checkout-title">Confirm demo purchase</h2><p><strong>${escapeHTML(item.title)}</strong></p><p>Total: ${money(item.price)}</p><p>This is a simulation. No money will be charged. The artwork will be marked sold.</p><p class="form-message" role="status" aria-live="polite"></p><div class="actions"><button type="button" class="pill solid" data-confirm-purchase>Confirm fake purchase</button><button class="pill" value="cancel">Cancel</button></div></form></dialog>`);
      const dialog = checkout.querySelector("dialog");
      const open = checkout.querySelector("[data-open-checkout]");
      open.addEventListener("click", () => dialog.showModal());
      checkout.querySelector("[data-confirm-purchase]").addEventListener("click", async event => {
        const button = event.currentTarget;
        if (button.disabled) return;
        button.disabled = true;
        dialog.querySelector('button[value="cancel"]').disabled = true;
        try {
          const result = await request("purchases.php", { artworkId: Number(item.id), confirmDemo: true });
          try { sessionStorage.setItem("cae-demo-receipt", JSON.stringify({ saleId: result.saleId, title: result.artworkTitle, amount: result.amount })); }
          catch { /* Saved purchase history still supplies the receipt. */ }
          location.href = "account.html?purchased=1";
        } catch (error) {
          setMessage(dialog, error.message, true);
          if (error.status === 409) {
            open.disabled = true;
            open.textContent = "Artwork unavailable";
          } else button.disabled = false;
          dialog.querySelector('button[value="cancel"]').disabled = false;
        }
      });
    }
    copy.append(checkout);
  }

  async function renderExhibitions() {
    if (!document.querySelector(".page-exhibition")) return;
    const section = document.querySelector(".exhibition");
    section.className = "exhibition-gallery";
    try {
      const result = await api("exhibitions.php");
      const requested = new URLSearchParams(location.search).get("id");
      const intro = document.querySelector(".intro");
      const order = { Open: 0, Planned: 1, Closed: 2 };
      const exhibitions = result.exhibitions.sort((a, b) => order[a.status] - order[b.status] || b.startDate.localeCompare(a.startDate));
      if (requested) {
        if (!/^[1-9]\d*$/.test(requested)) throw new Error("Exhibition ID is invalid.");
        const { exhibition } = await api(`exhibitions.php?id=${Number(requested)}`);
        intro.querySelector("h1").textContent = exhibition.title;
        document.title = `${exhibition.title} | Campus Artwork Exhibit`;
        intro.querySelector(".eyebrow").textContent = `${exhibition.status.toUpperCase()} / ${exhibition.startDate}–${exhibition.endDate}`;
        intro.querySelector(".lead").textContent = exhibition.description;
        section.innerHTML = `<a class="pill" href="exhibition.html">← All exhibitions</a><section class="exhibition-detail"><div class="panel exhibition-location"><p class="eyebrow">VISIT THE EXHIBITION</p><h2>${escapeHTML(exhibition.location)}</h2><p>${escapeHTML(exhibition.building)} · ${roomLabel(exhibition.room)}</p><p>Morgan State University</p></div><h2>Inside the exhibition</h2><div class="exhibition-work-grid">${exhibition.artworks.map(item => artworkCard(item)).join("") || '<p>No artwork has been placed in this exhibition yet.</p>'}</div></section>`;
      } else {
        intro.querySelector("h1").textContent = "Campus exhibitions";
        intro.querySelector(".eyebrow").textContent = "EXPLORE OUR GALLERIES";
        intro.querySelector(".lead").textContent = "Student perspectives, shared stories and new ways to see our campus.";
        document.title = "Exhibitions | Campus Artwork Exhibit";
        section.replaceChildren();
      }
      const remaining = exhibitions.filter(item => String(item.id) !== requested);
      const gallery = document.createElement("section");
      gallery.className = "exhibition-directory";
      section.append(gallery);
      let page = 0;
      const draw = () => {
        const items = remaining.slice(page * 5, page * 5 + 5);
        gallery.innerHTML = `${requested ? '<h2>More exhibitions</h2>' : ''}<div class="exhibition-card-grid">${items.map((item, index) => {
          const fallback = ["assets/feature.png", "assets/bloom.png", "assets/roots.png", "assets/horizons.png", "assets/together.png"][index % 5];
          const source = item.previewImage && !/^https?:\/\/example\.edu\//i.test(item.previewImage) ? item.previewImage : fallback;
          return `<article class="art-card exhibition-tile"><a href="exhibition.html?id=${Number(item.id)}"><img class="art" src="${escapeHTML(source)}" data-fallback-src="${fallback}" alt="Artwork preview for ${escapeHTML(item.title)}" loading="lazy"><h2>${escapeHTML(item.title)}</h2></a><div class="exhibition-tile-copy"><p class="eyebrow">${escapeHTML(item.status.toUpperCase())} · ${escapeHTML(item.startDate)} – ${escapeHTML(item.endDate)}</p><p>${escapeHTML(item.description)}</p><p>${escapeHTML(item.location)} · ${escapeHTML(item.building)}, ${roomLabel(item.room)}</p><a class="pill" href="exhibition.html?id=${Number(item.id)}">View exhibition · ${Number(item.artworkCount)} ${Number(item.artworkCount) === 1 ? "work" : "works"} →</a></div></article>`;
        }).join("") || '<p>No exhibitions have been created yet.</p>'}</div>${remaining.length > 5 ? `<nav class="exhibition-pagination" aria-label="Exhibition pages"><button type="button" class="pill" data-prev ${page === 0 ? "disabled" : ""}>Previous</button><span role="status">Page ${page + 1} of ${Math.ceil(remaining.length / 5)}</span><button type="button" class="pill" data-next ${(page + 1) * 5 >= remaining.length ? "disabled" : ""}>Next</button></nav>` : ""}`;
        setupImageFallbacks(gallery);
        gallery.querySelector("[data-prev]")?.addEventListener("click", () => { page--; draw(); });
        gallery.querySelector("[data-next]")?.addEventListener("click", () => { page++; draw(); });
      };
      draw();
      setupImageFallbacks(section);
    } catch (error) {
      section.innerHTML = `<p role="alert">${escapeHTML(error.message)}</p><a class="pill" href="exhibition.html">All exhibitions</a>`;
    }
  }

  async function renderDiscover() {
    if (!document.querySelector(".page-discover")) return;
    try {
      const [art, exhibitions] = await Promise.all([api("artworks.php"), api("exhibitions.php")]);
      const feature = document.querySelector(".feature");
      const exhibition = exhibitions.exhibitions.find(item => item.status === "Open") || exhibitions.exhibitions[0];
      if (exhibition) {
        feature.querySelector(".panel").innerHTML = `<p class="eyebrow">${escapeHTML(exhibition.status.toUpperCase())} · ${escapeHTML(exhibition.startDate)}–${escapeHTML(exhibition.endDate)}</p><h2>${escapeHTML(exhibition.title)}</h2><p>${escapeHTML(exhibition.description)}</p><p>${escapeHTML(exhibition.location)} · ${escapeHTML(exhibition.building)}, ${roomLabel(exhibition.room)}</p><a class="pill solid" href="exhibition.html?id=${Number(exhibition.id)}">View exhibition →</a>`;
      } else feature.innerHTML = "<p>No exhibitions have been created yet.</p>";
      document.querySelector(".closer .pair").innerHTML = art.artworks.slice(0, 2).map(artworkCard).join("") || "<p>No artwork has been registered yet.</p>";
      setupImageFallbacks(document.querySelector("main"));
    } catch (error) { reportBackendIssue(error); }
  }

  async function renderAdmin() {
    if (!document.querySelector(".page-admin")) return;
    const user = activeUser || await loadProfile();
    if (!user || user.role !== "Administrator") { location.href = "sign-in.html"; return; }
    const fillOptions = (select, items, label) => {
      const initial = select.querySelector("option")?.outerHTML || '<option value="">Choose</option>';
      select.innerHTML = initial + items.map(item => `<option value="${Number(item.id)}">${escapeHTML(label(item))}</option>`).join("");
    };
    const refresh = async () => {
      const data = await api("admin.php", { method: "GET" });
      fillOptions(document.querySelector("#exhibition-location"), data.locations, item => `${item.name} · ${item.building}, ${item.room}`);
      fillOptions(document.querySelector("#sale-artwork"), data.artworks, item => `${item.title} · ${item.artistName} · ${money(item.price)}`);
      fillOptions(document.querySelector("#sale-customer"), data.customers, item => `${item.firstName} ${item.lastName} · ${item.email}`);
      fillOptions(document.querySelector("#placement-exhibition"), data.exhibitions, item => `${item.title} · ${item.status}`);
      fillOptions(document.querySelector("#placement-artwork"), data.displayArtworks, item => `${item.title} · ${item.artistName} · ${item.status}`);
      const list = document.querySelector('[data-admin-list="exhibitions"]');
      list.innerHTML = data.exhibitions.length ? data.exhibitions.map(item => `<article class="admin-list-item"><strong>${escapeHTML(item.title)}</strong><span>${escapeHTML(item.status)}</span></article>`).join("") : "<p>No exhibitions have been created yet.</p>";
    };
    try { await refresh(); }
    catch (error) { reportBackendIssue(error); }
    document.querySelectorAll("[data-admin-form]").forEach(form => form.addEventListener("submit", async event => {
      event.preventDefault();
      const data = new FormData(form);
      let payload;
      const formType = form.dataset.adminForm;
      if (formType === "location") payload = { action: "createLocation", name: data.get("name"), building: data.get("building"), room: data.get("room"), address: data.get("address") };
      if (formType === "exhibition") payload = { action: "createExhibition", locationId: data.get("locationId"), title: data.get("title"), description: data.get("description"), startDate: data.get("startDate"), endDate: data.get("endDate"), status: data.get("status") };
      if (formType === "sale") payload = { action: "recordSale", artworkId: data.get("artworkId"), customerId: data.get("customerId") };
      if (formType === "placement") payload = { action: "assignArtwork", exhibitionId: data.get("exhibitionId"), artworkId: data.get("artworkId"), label: data.get("label"), position: data.get("position") };
      try {
        await formRequest(form, "admin.php", payload);
        setMessage(form, formType === "sale" ? "Sale recorded. The artwork is now marked sold." : formType === "placement" ? "Artwork placement saved." : "Saved to the database.");
        if (formType === "location" || formType === "sale" || formType === "placement") form.reset();
        await refresh();
      } catch (error) { setMessage(form, error.message, true); }
    }));
  }

  async function initialize() {
    // Bind submit handlers before awaiting the session request.
    authForms();
    bindArtworkDeletion();
    setupImageFallbacks();
    try {
      const result = await api("auth.php", { method: "GET" });
      activeUser = result.user;
    } catch (error) { reportBackendIssue(error); }
    updateNavigation();
    await Promise.all([profileForm(), artworkForm(), renderCollection(), renderStudio(), renderAccount(), renderArtists(), renderArtworkDetail(), renderExhibitions(), renderDiscover(), renderAdmin()]);
  }

  initialize();
})();
