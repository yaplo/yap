use "lib/chunk.yap"
use "lib/bool.yap"

seq Dyn::Config
{
    DEFAULT_CAPACITY = 0x10,
}

seq Dyn
{
    SIZE,
    CAPACITY,
    CONTAINER,
}

/// @returns:  Size of an array.
/// @arg list: The list whose size you want.
/// @note:     Uses Dyn::SIZE.
/// @tags:     length len size
fn Dyn::Size(list)
{
    return list.Dyn::SIZE;
}
fn Dyn::Ptr(list)
    // shorthand for get/set access.
{
    return list.Dyn::CONTAINER;
}


fn Dyn::Create()
{
    put list = Chunk::New(Dyn);
    put list.Dyn::SIZE      = 0;
    put list.Dyn::CAPACITY  = Dyn::Config::DEFAULT_CAPACITY;
    put list.Dyn::CONTAINER = Chunk::New(Dyn::Config::DEFAULT_CAPACITY);
    return list;
}

fn Dyn::Copy(src)
{
    put ptr = Dyn::Ptr(src);

    put dst = Dyn::Create();
    put dst.Dyn::SIZE      = Dyn::Size(src);
    put dst.Dyn::CAPACITY  = Chunk::Size(ptr);
    put dst.Dyn::CONTAINER = Chunk::Copy(ptr);

    return dst;
}


fn Dyn::Void(list)
{
    Chunk::Void(list.Dyn::CONTAINER);
    Chunk::Void(list);
}


fn Dyn::Recap(list, cap)
{
    jump invalid ~ cap == 0;
    jump invalid ~ cap < list.Dyn::SIZE;

    put container = Chunk::New(cap);

    Mem::Cpy(
        container,
        list.Dyn::CONTAINER,
        list.Dyn::SIZE,
    );

    Chunk::Void(list.Dyn::CONTAINER);

    put list.Dyn::CAPACITY  = cap;
    put list.Dyn::CONTAINER = container;

    return Bool::TRUE;

lab invalid;
    return Bool::FALSE;
}


fn Dyn::Inc(list)
{
    put capa = list.Dyn::CAPACITY;
    put size = Dyn::Size(list);
    put bigg = capa << 1;

    jump fine ~ capa > size;
        Dyn::Recap(list, bigg); 
    lab fine; 

    put list.Dyn::SIZE = size + 1;
    return size;
}

fn Dyn::Insert(list, index, elem)
    // returns success.
    // only failure is bounds violation. 
{
    jump out_of_bounds ~ index > (list.Dyn::SIZE);
    Dyn::Inc(list);
    put pos = Dyn::Ptr(list) : index;

    Mem::CpyB(
        pos : 1, pos,
        Dyn::Size(list) - index,
    );

    put (list.Dyn::CONTAINER).index = elem;

    return Bool::TRUE;
lab out_of_bounds;
    return Bool::FALSE;
}



fn Dyn::Erase(list, index)
    // returns success.
    // only failure is bounds violation. 
{
    jump out_of_bounds ~ Dyn::Size(list) == 0;
    put new_size = (list.Dyn::SIZE) - 1;
    put pos = Dyn::Ptr(list) : index;

    Mem::CpyF(
        pos, pos : 1,
        new_size - index,
    );

    put list.Dyn::SIZE = new_size;
    
    return Bool::TRUE;
lab out_of_bounds;
    return Bool::FALSE;
}


fn Dyn::Push(list, elem)
    // push to end of list.
{
    put idx = Dyn::Inc(list);
    put Dyn::Ptr(list).idx = elem;
}

fn Dyn::Pop(list)
    // pop from end of list.
{
    jump empty ~ (list.Dyn::SIZE) == 0;

    put new_size = (list.Dyn::SIZE) - 1;
    put elem = Dyn::Ptr(list).new_size;
    put list.Dyn::SIZE = new_size;

    return elem;

lab empty;
    return Mem::NULL;
}



fn Dyn::Merge(list, other)
{
    put list_size  = Dyn::Size(list);
    put other_size = Dyn::Size(other);

    put new_size = list_size + other_size;
    Dyn::Recap(list, new_size);

    Mem::Cpy(
        Dyn::Ptr(list ) : Dyn::Size(list ),
        Dyn::Ptr(other),  Dyn::Size(other),
    );

    put list.Dyn::SIZE = new_size;
}


