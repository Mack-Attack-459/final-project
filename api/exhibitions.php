<?php
declare(strict_types=1);
require_once __DIR__ . '/common.php';

try {
    require_method('GET');
    $query = 'SELECT e.exhibition_id AS id, e.exhibition_title AS title, e.description, e.start_date AS startDate, e.end_date AS endDate, e.exhibition_status AS status, l.location_name AS location, l.building_name AS building, l.room_number AS room, (SELECT w.image_url FROM ExhibitionArtwork preview JOIN Artwork w ON w.artwork_id = preview.artwork_id WHERE preview.exhibition_id = e.exhibition_id ORDER BY preview.display_position LIMIT 1) AS previewImage, COUNT(ea.artwork_id) AS artworkCount FROM Exhibition e JOIN Location l ON l.location_id = e.location_id LEFT JOIN ExhibitionArtwork ea ON ea.exhibition_id = e.exhibition_id GROUP BY e.exhibition_id ORDER BY e.start_date DESC';
    $result = db()->query($query);
    $items = $result->fetch_all(MYSQLI_ASSOC);
    if (isset($_GET['id'])) {
        $id = filter_var($_GET['id'], FILTER_VALIDATE_INT);
        if (!$id || $id < 1) respond(['error' => 'Exhibition ID is invalid.'], 400);
        $selected = null;
        foreach ($items as $item) if ((int)$item['id'] === $id) $selected = $item;
        if (!$selected) respond(['error' => 'Exhibition was not found.'], 404);
        $statement = db()->prepare('SELECT w.artwork_id AS id, w.title, w.image_url AS imageUrl, w.medium, w.asking_price AS price, w.availability_status AS availability, ar.display_name AS artistName FROM ExhibitionArtwork ea JOIN Artwork w ON w.artwork_id = ea.artwork_id JOIN Artist ar ON ar.artist_id = w.artist_id WHERE ea.exhibition_id = ? ORDER BY ea.display_position');
        $statement->bind_param('i', $id);
        $statement->execute();
        $selected['artworks'] = $statement->get_result()->fetch_all(MYSQLI_ASSOC);
        respond(['exhibition' => $selected]);
    }
    respond(['exhibitions' => $items]);
} catch (Throwable $error) {
    handle_api_error($error);
}
