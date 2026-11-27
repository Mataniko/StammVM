/* ScummVM - Graphic Adventure Engine
 *
 * ScummVM is the legal property of its developers, whose names
 * are too numerous to list here. Please refer to the COPYRIGHT
 * file distributed with this source distribution.
 *
 * This program is free software: you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program.  If not, see <http://www.gnu.org/licenses/>.
 *
 */

#include "backends/fs/stdfs/stdfs-factory.h"
#include "backends/fs/stdiostream.h"

#include <filesystem>
#include <fstream>
#include <string>

namespace fs = std::filesystem;

class StdFSNode : public AbstractFSNode {
public:
	StdFSNode(const fs::path &p) : _path(p) {}

	bool exists() const override {
		std::error_code ec;
		return fs::exists(_path, ec);
	}

	Common::U32String getDisplayName() const override {
		return Common::U32String(getName().c_str());
	}

	Common::String getName() const override {
		return Common::String(_path.filename().string().c_str());
	}

	Common::String getPath() const override {
		return Common::String(_path.string().c_str());
	}

	bool isDirectory() const override {
		std::error_code ec;
		return fs::is_directory(_path, ec);
	}

	bool isReadable() const override {
		return exists();
	}

	bool isWritable() const override {
		return exists();
	}

	bool getChildren(AbstractFSList &list, ListMode mode, bool hidden) const override {
		std::error_code ec;
		if (!fs::is_directory(_path, ec))
			return false;

		for (const auto &entry : fs::directory_iterator(_path, ec)) {
			bool isDir = entry.is_directory(ec);
			if (mode == Common::FSNode::kListDirectoriesOnly && !isDir)
				continue;
			if (mode == Common::FSNode::kListFilesOnly && isDir)
				continue;

			list.push_back(new StdFSNode(entry.path()));
		}
		return true;
	}

	AbstractFSNode *getChild(const Common::String &name) const override {
		return new StdFSNode(_path / name.c_str());
	}

	AbstractFSNode *getParent() const override {
		if (_path.has_parent_path())
			return new StdFSNode(_path.parent_path());
		return new StdFSNode(_path);
	}

	Common::SeekableReadStream *createReadStream() override {
		return StdioStream::makeFromPath(getPath(), StdioStream::WriteMode_Read);
	}

	Common::SeekableWriteStream *createWriteStream(bool atomic) override {
		return StdioStream::makeFromPath(getPath(), atomic ? StdioStream::WriteMode_WriteAtomic : StdioStream::WriteMode_Write);
	}

	bool createDirectory() override {
		std::error_code ec;
		return fs::create_directory(_path, ec);
	}

private:
	fs::path _path;
};

AbstractFSNode *StdFilesystemFactory::makeCurrentDirectoryFileNode() const {
	std::error_code ec;
	return new StdFSNode(fs::current_path(ec));
}

AbstractFSNode *StdFilesystemFactory::makeFileNodePath(const Common::String &path) const {
	return new StdFSNode(fs::u8path(path.c_str()));
}

AbstractFSNode *StdFilesystemFactory::makeRootFileNode() const {
	return new StdFSNode(fs::path("/"));
}
