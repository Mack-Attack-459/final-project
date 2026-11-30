"""Integration checks. Run ONLY against a disposable database; creates demo records."""
import http.cookiejar
import json
import os
import urllib.error
import urllib.request
import uuid

BASE = os.environ.get('CAE_TEST_URL', 'http://127.0.0.1:8000').rstrip('/')
assert os.environ.get('CAE_TEST_DISPOSABLE') == '1', 'Set CAE_TEST_DISPOSABLE=1 after configuring a disposable database.'

def client():
    return urllib.request.build_opener(urllib.request.HTTPCookieProcessor(http.cookiejar.CookieJar()))

def call(opener, path, data=None, status=200, method=None):
    request = urllib.request.Request(BASE + '/api/' + path, data=json.dumps(data).encode() if data is not None else None, headers={'Content-Type': 'application/json'}, method=method)
    try:
        response = opener.open(request)
    except urllib.error.HTTPError as error:
        response = error
    result = json.load(response)
    assert response.code == status, (path, response.code, result)
    return result

visitor, artist, customer, admin = [client() for _ in range(4)]
call(visitor, 'profile.php', status=401)
call(visitor, 'admin.php', status=401)
call(visitor, 'purchases.php', {'artworkId': 1, 'confirmDemo': True}, 401)
artworks = call(visitor, 'artworks.php')['artworks']
assert len(artworks) >= 15
call(visitor, 'artworks.php?id=99999999', status=404)
call(visitor, 'exhibitions.php?id=bad', status=400)
call(visitor, 'auth.php', {'action': 'signin', 'email': 'amina.cole@example.edu', 'password': 'wrong'}, 401)
call(admin, 'auth.php', {'action': 'signin', 'email': 'morgan.james@example.edu', 'password': 'demo-password-01!'})
key = uuid.uuid4().hex[:10]
for opener, role in [(artist, 'Artist'), (customer, 'Customer')]:
    call(opener, 'auth.php', {'action': 'signup', 'firstName': 'Review', 'lastName': key, 'email': role.lower() + key + '@example.edu', 'password': 'review-password-01!', 'role': role})
call(customer, 'admin.php', status=403)
call(artist, 'purchases.php', {'artworkId': 1, 'confirmDemo': True}, 403)
profile = {'displayName': 'Review Artist ' + key, 'biography': 'Integration test artist.', 'medium': 'Photography', 'photoUrl': 'https://example.edu/review.jpg'}
call(artist, 'profile.php', profile)
call(artist, 'profile.php', {'email': 'updated' + key + '@example.edu'})
loaded = call(artist, 'profile.php')['user']['profile']
assert loaded['display_name'] == profile['displayName'] and loaded['biography'] == profile['biography']
call(artist, 'profile.php', {'photoUrl': 'javascript:alert(1)'}, 422)
assert call(artist, 'profile.php')['user']['profile']['biography'] == profile['biography']
artwork = {'title': 'Review work ' + key, 'description': 'Disposable integration-test artwork.', 'medium': 'Photography', 'year': 2026, 'imageUrl': 'https://example.edu/review.jpg', 'price': '32.50', 'availability': 'Available'}
call(customer, 'artworks.php', artwork, 403)
call(artist, 'artworks.php', {**artwork, 'price': '-1'}, 422)
id = call(artist, 'artworks.php', artwork, 201)['id']
assert call(artist, 'artworks.php?mine=1')['stats']['sales'] == 0
loc = call(admin, 'admin.php', {'action': 'createLocation', 'name': 'Review ' + key, 'building': 'Test', 'room': '123', 'address': 'Test only'}, 201)['id']
exhibition = {'action': 'createExhibition', 'locationId': loc, 'title': 'Review show ' + key, 'description': 'Disposable test show.', 'startDate': '2026-11-01', 'endDate': '2026-12-01', 'status': 'Open'}
call(admin, 'admin.php', {**exhibition, 'startDate': '2026-02-30'}, 422)
show = call(admin, 'admin.php', exhibition, 201)['id']
placement = {'action': 'assignArtwork', 'exhibitionId': show, 'artworkId': id, 'label': 'Review work', 'position': 1}
call(admin, 'admin.php', placement, 201)
call(admin, 'admin.php', placement, 409)
assert call(visitor, 'exhibitions.php?id=' + str(show))['exhibition']['artworks'][0]['id'] == id
assert call(visitor, 'artworks.php?id=' + str(id))['artwork']['exhibitions'][0]['id'] == show
call(customer, 'purchases.php', {'artworkId': id}, 422)
sale = call(customer, 'purchases.php', {'artworkId': id, 'confirmDemo': True}, 201)
assert sale['demo'] and sale['amount'] == '32.50'
call(customer, 'purchases.php', {'artworkId': id, 'confirmDemo': True}, 409)
assert call(visitor, 'artworks.php?id=' + str(id))['artwork']['availability'] == 'Sold'
assert call(customer, 'purchases.php')['purchases'][0]['id'] == sale['saleId']
stats = call(artist, 'artworks.php?mine=1')['stats']
assert stats['sales'] == 1 and stats['exhibitions'] == 1, stats
unsellable = call(artist, 'artworks.php', {**artwork, 'title': 'Not for sale ' + key, 'availability': 'Not for Sale', 'price': ''}, 201)['id']
call(customer, 'purchases.php', {'artworkId': unsellable, 'confirmDemo': True}, 409)
# Only the owning artist can delete; preserve all recorded sale history.
call(visitor, 'artworks.php', {'artworkId': unsellable}, 401, method='DELETE')
call(customer, 'artworks.php', {'artworkId': unsellable}, 403, method='DELETE')
call(artist, 'artworks.php', {'artworkId': id}, 409, method='DELETE')
call(admin, 'admin.php', {**placement, 'artworkId': unsellable, 'position': 2}, 201)
call(artist, 'artworks.php', {'artworkId': unsellable}, method='DELETE')
call(visitor, 'artworks.php?id=' + str(unsellable), status=404)
assert len(call(visitor, 'exhibitions.php?id=' + str(show))['exhibition']['artworks']) == 1
# Account photos persist for customer accounts and sync with public artist profiles.
call(customer, 'profile.php', {'photoUrl': 'https://example.edu/customer-photo.png'})
assert call(customer, 'auth.php')['user']['profile_photo_url'] == 'https://example.edu/customer-photo.png'
call(customer, 'profile.php', {'photoUrl': 'javascript:alert(1)'}, 422)
call(customer, 'profile.php', {'photoUrl': ''})
assert call(customer, 'profile.php')['user']['profile_photo_url'] == ''
call(artist, 'profile.php', {'photoUrl': 'https://example.edu/artist-photo.png'})
artist_profile = call(artist, 'profile.php')['user']
assert artist_profile['profile_photo_url'] == artist_profile['profile']['profile_photo_url'] == 'https://example.edu/artist-photo.png'
call(customer, 'auth.php', {'action': 'signout'})
assert call(customer, 'auth.php')['user'] is None
call(customer, 'purchases.php', status=401)
print('PASS: sessions, roles, profiles, validation, artwork, exhibition placement, demo checkout, duplicate protection, purchase history, studio stats, owner deletion and sale protection, sign-out')
