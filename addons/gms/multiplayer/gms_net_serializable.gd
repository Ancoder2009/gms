@abstract
extends RefCounted
class_name GMSNetSerializable

## An interface that represents a object that can be sent over the network

## Packs and returns data from the [class GMSNetSerializable] and returns
@abstract func pack() -> PackedByteArray

## Unpacks data into the [class GMSNetSerializable] and returns true if the operation was succesful
@abstract func unpack(data: PackedByteArray) -> bool