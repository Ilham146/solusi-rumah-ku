<?php

namespace App\Modules\Bookings\Enums;

enum BookingActorType: string
{
    case Customer = 'customer';
    case Technician = 'technician';
    case Admin = 'admin';
    case System = 'system';
}
