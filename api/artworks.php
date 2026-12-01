<?php
declare(strict_types=1);
require_once __DIR__ . '/common.php';

try {
    if ($_SERVER['REQUEST_METHOD'] === 'GET') {
        $query = 'SELECT w.artwork_id AS id, w.artist_id, w.title, w.description, w.medium, w.creation_year AS year, w.image_url AS imageUrl, w.asking_price AS price, w.availability_status AS availability, w.source_creator AS sourceCreator, w.source_url AS sourceUrl, w.source_credit AS sourceCredit, w.source_license AS sourceLicense, ar.display_name AS artistName, ar.account_id AS ownerId FROM Artwork w JOIN Artist ar ON ar.artist_id = w.artist_id';
        if (isset($_GET['id'])) {
            $id = filter_var($_GET['id'], FILTER_VALIDATE_INT);
            if (!$id) respond(['error' => 'Artwork ID is invalid.'], 400);
            $statement = db()->prepare($query . ' WHERE w.artwork_id = ?');
            $statement->bind_param('i', $id);
            $statement->execute();
            $item = $statement->get_result()->fetch_assoc();
            if (!$item) respond(['error' => 'Artwork was not found.'], 404);
            $placements = db()->prepare('SELECT e.exhibition_id AS id, e.exhibition_title AS title, l.location_name AS location, l.building_name AS building, l.room_number AS room, ea.display_label AS label, ea.display_position AS position FROM ExhibitionArtwork ea JOIN Exhibition e ON e.exhibition_id = ea.exhibition_id JOIN Location l ON l.location_id = e.location_id WHERE ea.artwork_id = ? ORDER BY e.start_date DESC');
            $placements->bind_param('i', $id);
            $placements->execute();
            $item['exhibitions'] = $placements->get_result()->fetch_all(MYSQLI_ASSOC);
            respond(['artwork' => $item]);
        }
        // Apply public collection filters in SQL so the database returns only matching artwork.
        $conditions = [];
        $values = [];
        $types = '';
        if (($_GET['mine'] ?? '') === '1') {
            $user = require_role('Artist');
            $conditions[] = 'ar.account_id = ?';
            $values[] = $user['account_id'];
            $types .= 'i';
        } else {
            $medium = (string)($_GET['medium'] ?? 'all');
            $availability = (string)($_GET['availability'] ?? 'any');
            if (!in_array($medium, ['all', 'painting', 'photo', 'other'], true)) {
                respond(['error' => 'Choose a valid artwork medium filter.'], 400);
            }
            if (!in_array($availability, ['any', 'available', 'sold', 'unavailable'], true)) {
                respond(['error' => 'Choose a valid artwork availability filter.'], 400);
            }

            $mediumPattern = '(paint|acrylic|oil|watercolou?r|gouache|tempera|photo|photograph|camera)';
            if ($medium === 'painting') {
                $conditions[] = "LOWER(w.medium) REGEXP '(paint|acrylic|oil|watercolou?r|gouache|tempera)'";
            } elseif ($medium === 'photo') {
                $conditions[] = "LOWER(w.medium) REGEXP '(photo|photograph|camera)'";
            } elseif ($medium === 'other') {
                $conditions[] = 'LOWER(w.medium) NOT REGEXP ?';
                $values[] = $mediumPattern;
                $types .= 's';
            }

            $availabilityValues = [
                'available' => 'Available',
                'sold' => 'Sold',
                'unavailable' => 'Not for Sale',
            ];
            if ($availability !== 'any') {
                $conditions[] = 'w.availability_status = ?';
                $values[] = $availabilityValues[$availability];
                $types .= 's';
            }
        }

        $where = $conditions ? ' WHERE ' . implode(' AND ', $conditions) : '';
        $statement = db()->prepare($query . $where . ' ORDER BY w.artwork_id DESC');
        if ($values) {
            // Bind all selected filters as parameters rather than inserting user input into SQL.
            $bindValues = [$types];
            foreach ($values as $index => $value) $bindValues[] = &$values[$index];
            call_user_func_array([$statement, 'bind_param'], $bindValues);
        }
        $statement->execute();
        $items = $statement->get_result()->fetch_all(MYSQLI_ASSOC);
        $payload = ['artworks' => $items];
        if (($_GET['mine'] ?? '') === '1') {
            $stats = db()->prepare("SELECT (SELECT COUNT(DISTINCT ea.exhibition_id) FROM ExhibitionArtwork ea JOIN Artwork w ON w.artwork_id = ea.artwork_id JOIN Artist ar ON ar.artist_id = w.artist_id WHERE ar.account_id = ?) AS exhibitions, (SELECT COUNT(*) FROM Sale s JOIN Artwork w ON w.artwork_id = s.artwork_id JOIN Artist ar ON ar.artist_id = w.artist_id WHERE ar.account_id = ? AND s.sale_status = 'Completed') AS sales");
            $stats->bind_param('ii', $user['account_id'], $user['account_id']);
            $stats->execute();
            $payload['stats'] = $stats->get_result()->fetch_assoc();
        }
        respond($payload);
    }

    if ($_SERVER['REQUEST_METHOD'] === 'DELETE') {
        $user = require_role('Artist');
        $data = read_json();
        $id = filter_var($data['artworkId'] ?? null, FILTER_VALIDATE_INT);
        if (!$id || $id < 1) respond(['error' => 'Choose a valid artwork.'], 422);
        $connection = db();
        $connection->begin_transaction();
        try {
            $statement = $connection->prepare('SELECT w.artwork_id FROM Artwork w JOIN Artist ar ON ar.artist_id = w.artist_id WHERE w.artwork_id = ? AND ar.account_id = ? FOR UPDATE');
            $statement->bind_param('ii', $id, $user['account_id']);
            $statement->execute();
            if (!$statement->get_result()->fetch_assoc()) {
                $connection->rollback();
                respond(['error' => 'Artwork was not found in your profile.'], 404);
            }
            $statement = $connection->prepare('SELECT sale_id FROM Sale WHERE artwork_id = ? LIMIT 1');
            $statement->bind_param('i', $id);
            $statement->execute();
            if ($statement->get_result()->fetch_assoc()) {
                $connection->rollback();
                respond(['error' => 'Artwork with a recorded sale cannot be deleted. Its purchase history must be retained.'], 409);
            }
            $statement = $connection->prepare('DELETE FROM ExhibitionArtwork WHERE artwork_id = ?');
            $statement->bind_param('i', $id);
            $statement->execute();
            $statement = $connection->prepare('DELETE FROM Artwork WHERE artwork_id = ?');
            $statement->bind_param('i', $id);
            $statement->execute();
            $connection->commit();
            respond(['ok' => true]);
        } catch (Throwable $error) {
            $connection->rollback();
            throw $error;
        }
    }

    require_method('POST');
    $user = require_role('Artist');
    $data = read_json();
    $title = trim((string)($data['title'] ?? ''));
    $description = trim((string)($data['description'] ?? ''));
    $medium = trim((string)($data['medium'] ?? ''));
    $image = trim((string)($data['imageUrl'] ?? ''));
    $year = filter_var($data['year'] ?? null, FILTER_VALIDATE_INT);
    $availability = (string)($data['availability'] ?? 'Available');
    $priceText = trim((string)($data['price'] ?? ''));
    $price = $priceText === '' ? null : filter_var($priceText, FILTER_VALIDATE_FLOAT);
    if ($title === '' || $description === '' || $medium === '' || !valid_image_url($image) || !$year || $year < 1901 || $year > 2155 || !in_array($availability, ['Available', 'Not for Sale'], true) || ($priceText !== '' && ($price === false || $price < 0))) {
        respond(['error' => 'Enter a title, description, medium, valid image URL, year, and valid price.'], 422);
    }
    $statement = db()->prepare('SELECT artist_id FROM Artist WHERE account_id = ?');
    $statement->bind_param('i', $user['account_id']);
    $statement->execute();
    $artist = $statement->get_result()->fetch_assoc();
    if (!$artist) respond(['error' => 'Artist profile was not found.'], 409);
    $statement = db()->prepare('INSERT INTO Artwork (artist_id, title, description, medium, creation_year, image_url, asking_price, availability_status) VALUES (?, ?, ?, ?, ?, ?, ?, ?)');
    $statement->bind_param('isssssss', $artist['artist_id'], $title, $description, $medium, $year, $image, $price, $availability);
    $statement->execute();
    respond(['ok' => true, 'id' => db()->insert_id], 201);
} catch (Throwable $error) {
    handle_api_error($error);
}
