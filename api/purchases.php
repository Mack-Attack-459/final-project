<?php
declare(strict_types=1);
require_once __DIR__ . '/common.php';

try {
    $user = require_role('Customer');
    if ($_SERVER['REQUEST_METHOD'] === 'GET') {
        $statement = db()->prepare("SELECT s.sale_id AS id, s.sale_date AS saleDate, s.sale_amount AS amount, s.sale_status AS status, w.title AS artworkTitle, w.image_url AS imageUrl, ar.display_name AS artistName FROM Sale s JOIN Customer c ON c.customer_id = s.customer_id JOIN Artwork w ON w.artwork_id = s.artwork_id JOIN Artist ar ON ar.artist_id = w.artist_id WHERE c.account_id = ? ORDER BY s.sale_date DESC, s.sale_id DESC");
        $statement->bind_param('i', $user['account_id']);
        $statement->execute();
        respond(['purchases' => $statement->get_result()->fetch_all(MYSQLI_ASSOC)]);
    }

    require_method('POST');
    $data = read_json();
    $id = filter_var($data['artworkId'] ?? null, FILTER_VALIDATE_INT);
    if (!$id || $id < 1 || ($data['confirmDemo'] ?? false) !== true) {
        respond(['error' => 'Choose an artwork and confirm this is a demo purchase.'], 422);
    }
    $connection = db();
    $connection->begin_transaction();
    try {
        $statement = $connection->prepare('SELECT title, asking_price, availability_status FROM Artwork WHERE artwork_id = ? FOR UPDATE');
        $statement->bind_param('i', $id);
        $statement->execute();
        $artwork = $statement->get_result()->fetch_assoc();
        if (!$artwork || $artwork['availability_status'] !== 'Available' || $artwork['asking_price'] === null) {
            $connection->rollback();
            respond(['error' => 'This artwork is no longer available for purchase.'], 409);
        }
        $statement = $connection->prepare('SELECT customer_id FROM Customer WHERE account_id = ?');
        $statement->bind_param('i', $user['account_id']);
        $statement->execute();
        $customer = $statement->get_result()->fetch_assoc();
        // The academic schema requires an administrator to record every sale.
        // The demo checkout uses the first active gallery administrator as its recorder.
        $recorder = $connection->query("SELECT account_id FROM Account WHERE role = 'Administrator' AND account_status = 'Active' ORDER BY account_id LIMIT 1")->fetch_assoc();
        if (!$customer || !$recorder) {
            $connection->rollback();
            respond(['error' => 'Demo checkout needs a customer profile and an active gallery administrator.'], 409);
        }
        $statement = $connection->prepare("INSERT INTO Sale (artwork_id, customer_id, recorded_by_account_id, sale_date, sale_amount, sale_status) VALUES (?, ?, ?, NOW(), ?, 'Completed')");
        $statement->bind_param('iiid', $id, $customer['customer_id'], $recorder['account_id'], $artwork['asking_price']);
        $statement->execute();
        $saleId = $connection->insert_id;
        $connection->commit();
        respond(['ok' => true, 'demo' => true, 'saleId' => $saleId, 'artworkTitle' => $artwork['title'], 'amount' => $artwork['asking_price']], 201);
    } catch (Throwable $error) {
        $connection->rollback();
        throw $error;
    }
} catch (Throwable $error) {
    handle_api_error($error);
}
